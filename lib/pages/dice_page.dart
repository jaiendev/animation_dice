import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as vmath;
import 'package:sensors_plus/sensors_plus.dart';
import '../models/roll_style.dart';
import '../widgets/dice_3d.dart';

class DiceShakePage extends StatefulWidget {
  const DiceShakePage({super.key});
  @override
  State<DiceShakePage> createState() => _DiceShakePageState();
}

class _DiceShakePageState extends State<DiceShakePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        _start = _snapToRightAngles(_target);
      }
    });
  vmath.Vector3 _start = vmath.Vector3(-0.55, 0.75, 0.05);
  vmath.Vector3 _target = vmath.Vector3.zero();
  final math.Random _rand = math.Random();
  Curve _curve = Curves.fastOutSlowIn;
  List<vmath.Vector3> _seq = [];
  List<double> _weights = const [0.5, 0.3, 0.2];
  StreamSubscription<AccelerometerEvent>? _shakeSub;
  int _lastShakeMs = 0;

  double get _t => _curve.transform(_controller.value);

  vmath.Vector3 _lerpVec3(vmath.Vector3 a, vmath.Vector3 b, double t) =>
      vmath.Vector3(
          a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t);

  @override
  void initState() {
    super.initState();
    _shakeSub = accelerometerEventStream().listen((e) {
      final double gX = e.x / 9.80665;
      final double gY = e.y / 9.80665;
      final double gZ = e.z / 9.80665;
      final double gForce = math.sqrt(gX * gX + gY * gY + gZ * gZ);
      final int now = DateTime.now().millisecondsSinceEpoch;
      if (gForce > 2.7 &&
          !_controller.isAnimating &&
          now - _lastShakeMs > 800) {
        _lastShakeMs = now;
        _rollToFace(null);
      }
    }, cancelOnError: true);
  }

  vmath.Vector3 _anglesAt(double p) {
    if (_seq.isEmpty) return _start;
    final List<double> cum = [];
    double acc = 0;
    for (final w in _weights) {
      acc += w;
      cum.add(acc);
    }
    final double total = cum.isEmpty ? 1.0 : cum.last;
    final double t = (total == 0) ? 0 : p * total;
    int i = 0;
    double prev = 0;
    for (; i < cum.length; i++) {
      if (t <= cum[i]) break;
      prev = cum[i];
    }
    if (i >= _seq.length - 1) return _seq.last;
    final double w = _weights[i];
    final double local = w == 0 ? 0 : (t - prev) / w;
    return _lerpVec3(_seq[i], _seq[i + 1], local);
  }

  double get _rx => _anglesAt(_t).x;
  double get _ry => _anglesAt(_t).y;
  double get _rz {
    final double base = _anglesAt(_t).z;
    final double fade =
        _t < 0.9 ? 1.0 : (1.0 - (_t - 0.9) / 0.1).clamp(0.0, 1.0);
    return base * fade;
  }

  void _rollToFace(int? value, {RollStyle? style}) {
    final int face = value ?? (1 + _rand.nextInt(6));
    final _Angles base = _faceAngles(face);
    final vmath.Vector3 s0 = _normalizeAngles(_start);
    final RollStyle s =
        style ?? RollStyle.values[_rand.nextInt(RollStyle.values.length)];
    _curve = Curves.fastOutSlowIn;

    int loopsX = 0, loopsY = 0;
    double rzBias = (_rand.nextBool() ? 1 : -1) * 0.05;
    final bool sameFace = face == _faceFromAngles(_start);
    switch (s) {
      case RollStyle.tumbleForward:
        loopsX = sameFace ? 2 : 1;
        loopsY = 0;
        break;
      case RollStyle.tumbleBackward:
        loopsX = sameFace ? -2 : -1;
        loopsY = 0;
        break;
      case RollStyle.tumbleRight:
        loopsX = 0;
        loopsY = sameFace ? 2 : 1;
        break;
      case RollStyle.tumbleLeft:
        loopsX = 0;
        loopsY = sameFace ? -2 : -1;
        break;
      case RollStyle.wobble:
        loopsX = sameFace ? 2 : 1;
        loopsY = sameFace ? -2 : -1;
        rzBias = (_rand.nextBool() ? 1 : -1) * 0.04;
        break;
      case RollStyle.spin:
        loopsX = (_rand.nextBool() ? 1 : -1) * (sameFace ? 2 : 1);
        loopsY = (_rand.nextBool() ? 1 : -1) * (sameFace ? 2 : 1);
        break;
    }

    final vmath.Vector3 end = vmath.Vector3(
        base.rx + 2 * math.pi * loopsX, base.ry + 2 * math.pi * loopsY, rzBias);

    final int preXLoops = 1 + _rand.nextInt(2);
    final int preYLoops = 1 + _rand.nextInt(2);
    final double preKx = 2 * math.pi * preXLoops * (_rand.nextBool() ? 1 : -1);
    final double preKy = 2 * math.pi * preYLoops * (_rand.nextBool() ? 1 : -1);
    final double preRz = (_rand.nextBool() ? 1 : -1) * 0.08;
    final vmath.Vector3 s1 =
        vmath.Vector3(s0.x + preKx, s0.y + preKy, s0.z + preRz);

    const int tumbleLoops = 1;
    double tKx = 0.0, tKy = 0.0, tRz = 0.06;
    switch (s) {
      case RollStyle.tumbleForward:
        tKx = 2 * math.pi * tumbleLoops;
        tKy = 0.0;
        tRz = 0.06;
        break;
      case RollStyle.tumbleBackward:
        tKx = -2 * math.pi * tumbleLoops;
        tKy = 0.0;
        tRz = -0.06;
        break;
      case RollStyle.tumbleRight:
        tKy = 2 * math.pi * tumbleLoops;
        tKx = 0.0;
        tRz = 0.06;
        break;
      case RollStyle.tumbleLeft:
        tKy = -2 * math.pi * tumbleLoops;
        tKx = 0.0;
        tRz = -0.06;
        break;
      case RollStyle.wobble:
        tKx = 2 * math.pi;
        tKy = -2 * math.pi;
        tRz = (_rand.nextBool() ? 1 : -1) * 0.04;
        break;
      case RollStyle.spin:
        tKx = 2 * math.pi * tumbleLoops * (_rand.nextBool() ? 1 : -1);
        tKy = 2 * math.pi * tumbleLoops * (_rand.nextBool() ? 1 : -1);
        tRz = (_rand.nextBool() ? 1 : -1) * 0.05;
        break;
    }
    final vmath.Vector3 s2 = vmath.Vector3(s1.x + tKx, s1.y + tKy, s1.z + tRz);

    _seq = [s0, s1, s2, end];
    final double w0 = math.sqrt((s1.x - s0.x).abs() * (s1.x - s0.x).abs() +
        (s1.y - s0.y).abs() * (s1.y - s0.y).abs() +
        (s1.z - s0.z).abs() * (s1.z - s0.z).abs());
    final double w1 = math.sqrt((s2.x - s1.x).abs() * (s2.x - s1.x).abs() +
        (s2.y - s1.y).abs() * (s2.y - s1.y).abs() +
        (s2.z - s1.z).abs() * (s2.z - s1.z).abs());
    final double w2 = math.sqrt((end.x - s2.x).abs() * (end.x - s2.x).abs() +
        (end.y - s2.y).abs() * (end.y - s2.y).abs() +
        (end.z - s2.z).abs() * (end.z - s2.z).abs());
    final double sum = w0 + w1 + w2;
    _weights = sum > 0 ? [w0 / sum, w1 / sum, w2 / sum] : const [1.0];
    _target = end;
    _controller.forward(from: 0);
  }

  vmath.Vector3 _snapToRightAngles(vmath.Vector3 v) {
    double q(double a) {
      final double k = a / (math.pi / 2);
      final double r = k.roundToDouble();
      return r * (math.pi / 2);
    }

    return vmath.Vector3(q(v.x), q(v.y), 0.0);
  }

  vmath.Vector3 _normalizeAngles(vmath.Vector3 v) {
    double n(double a) {
      const double twoPi = math.pi * 2;
      double r = a % twoPi;
      if (r > math.pi) r -= twoPi;
      if (r < -math.pi) r += twoPi;
      return r;
    }

    return vmath.Vector3(n(v.x), n(v.y), n(v.z));
  }

  _Angles _faceAngles(int face) {
    switch (face) {
      case 1:
        return const _Angles(0, 0);
      case 2:
        return const _Angles(0, math.pi / 2);
      case 3:
        return const _Angles(math.pi / 2, 0);
      case 4:
        return const _Angles(-math.pi / 2, 0);
      case 5:
        return const _Angles(0, -math.pi / 2);
      case 6:
      default:
        return const _Angles(0, math.pi);
    }
  }

  int _faceFromAngles(vmath.Vector3 v) {
    final vmath.Vector3 s = _snapToRightAngles(v);
    final double rx = s.x;
    final double ry = s.y;
    const double h = math.pi / 2;
    if (rx == 0 && ry == 0) return 1;
    if (rx == 0 && ry == h) return 2;
    if (rx == h && ry == 0) return 3;
    if (rx == -h && ry == 0) return 4;
    if (rx == 0 && ry == -h) return 5;
    if (rx == 0 && ry == math.pi) return 6;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Xúc xắc 3D')),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Dice3D(
                size: 160,
                rx: _rx,
                ry: _ry,
                rz: _rz,
                faceImages: const [
                  AssetImage('assets/img_1.png'),
                  AssetImage('assets/img_2.png'),
                  AssetImage('assets/img_3.png'),
                  AssetImage('assets/img_4.png'),
                  AssetImage('assets/img_5.png'),
                  AssetImage('assets/img_6.png'),
                ],
              ),
              const SizedBox(height: 60),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton(
                      onPressed: () => _rollToFace(null),
                      child: const Text('Lắc ngẫu nhiên')),
                  OutlinedButton(
                      onPressed: () =>
                          _rollToFace(null, style: RollStyle.tumbleForward),
                      child: const Text('Lăn xuống')),
                  OutlinedButton(
                      onPressed: () =>
                          _rollToFace(null, style: RollStyle.tumbleBackward),
                      child: const Text('Lăn lên')),
                  for (int i = 1; i <= 6; i++)
                    OutlinedButton(
                        onPressed: () => _rollToFace(i), child: Text('$i')),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _shakeSub?.cancel();
    _controller.dispose();
    super.dispose();
  }
}

class _Angles {
  final double rx;
  final double ry;
  const _Angles(this.rx, this.ry);
}
