import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as vmath;

class Dice3D extends StatelessWidget {
  final double size;
  final double rx;
  final double ry;
  final double rz;
  final Color faceColor;
  final Color pipColor;
  final List<ImageProvider?> faceImages;
  const Dice3D({
    super.key,
    required this.size,
    required this.rx,
    required this.ry,
    required this.rz,
    this.faceColor = Colors.white,
    this.pipColor = Colors.black,
    this.faceImages = const [],
  });

  @override
  Widget build(BuildContext context) {
    final vmath.Matrix4 rot = vmath.Matrix4.identity()
      ..rotateX(rx)
      ..rotateY(ry)
      ..rotateZ(rz);
    final vmath.Matrix4 persp = vmath.Matrix4.identity()..setEntry(3, 2, 0.001);
    final List<_FaceSpec> specs = [
      _FaceSpec(1, vmath.Matrix4.identity()..translate(0.0, 0.0, size / 2)),
      _FaceSpec(
          6,
          vmath.Matrix4.identity()
            ..rotateY(math.pi)
            ..translate(0.0, 0.0, size / 2)),
      _FaceSpec(
          2,
          vmath.Matrix4.identity()
            ..rotateY(-math.pi / 2)
            ..translate(0.0, 0.0, size / 2)),
      _FaceSpec(
          5,
          vmath.Matrix4.identity()
            ..rotateY(math.pi / 2)
            ..translate(0.0, 0.0, size / 2)),
      _FaceSpec(
          3,
          vmath.Matrix4.identity()
            ..rotateX(-math.pi / 2)
            ..translate(0.0, 0.0, size / 2)),
      _FaceSpec(
          4,
          vmath.Matrix4.identity()
            ..rotateX(math.pi / 2)
            ..translate(0.0, 0.0, size / 2)),
    ];
    final List<_FaceRender> faces = specs.map((spec) {
      final vmath.Matrix4 m = vmath.Matrix4.copy(rot)
        ..multiply(spec.transform)
        ..multiply(persp);
      final vmath.Vector3 p = vmath.Vector3.zero();
      m.transform3(p);
      return _FaceRender(value: spec.value, transform: m, depth: p.z);
    }).toList();
    final double thick = size * 0.02;
    final List<_FaceSpec> innerSpecs = [
      _FaceSpec(
          0, vmath.Matrix4.identity()..translate(0.0, 0.0, size / 2 - thick)),
      _FaceSpec(
          0,
          vmath.Matrix4.identity()
            ..rotateY(math.pi)
            ..translate(0.0, 0.0, size / 2 - thick)),
      _FaceSpec(
          0,
          vmath.Matrix4.identity()
            ..rotateY(-math.pi / 2)
            ..translate(0.0, 0.0, size / 2 - thick)),
      _FaceSpec(
          0,
          vmath.Matrix4.identity()
            ..rotateY(math.pi / 2)
            ..translate(0.0, 0.0, size / 2 - thick)),
      _FaceSpec(
          0,
          vmath.Matrix4.identity()
            ..rotateX(-math.pi / 2)
            ..translate(0.0, 0.0, size / 2 - thick)),
      _FaceSpec(
          0,
          vmath.Matrix4.identity()
            ..rotateX(math.pi / 2)
            ..translate(0.0, 0.0, size / 2 - thick)),
    ];
    final List<_FaceRender> innerFaces = innerSpecs.map((spec) {
      final vmath.Matrix4 m = vmath.Matrix4.copy(rot)
        ..multiply(spec.transform)
        ..multiply(persp);
      final vmath.Vector3 p = vmath.Vector3.zero();
      m.transform3(p);
      return _FaceRender(value: spec.value, transform: m, depth: p.z);
    }).toList();
    final List<_FaceRender> allFaces = [...faces, ...innerFaces]
      ..sort((a, b) => a.depth.compareTo(b.depth));
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: allFaces
            .map((f) => Transform(
                  alignment: Alignment.center,
                  transform: f.transform,
                  child: f.value == 0
                      ? _buildInner(size)
                      : _buildFace(size, f.value),
                ))
            .toList(),
      ),
    );
  }

  Widget _buildFace(double s, int value) {
    final ImageProvider? img =
        (value >= 1 && value <= 6 && faceImages.length >= value)
            ? faceImages[value - 1]
            : null;
    final double rOuter = s * 0.18;
    final double edge = math.max(1.0, s * 0.01);
    final double rOuterPlane = s * 0.12;
    final double inner = s - edge * 2;
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(rOuter - edge),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 6, spreadRadius: 0.5)
        ],
      ),
      child: Center(
        child: SizedBox(
          width: inner,
          height: inner,
          child: Container(
            decoration: BoxDecoration(
              color: img == null ? faceColor : null,
              // borderRadius: BorderRadius.circular(rOuter - edge),
            ),
            child: img != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(rOuter - edge),
                    child: Image(
                      image: img,
                      width: inner,
                      height: inner,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                    ),
                  )
                : _buildPips(inner, value),
          ),
        ),
      ),
    );
  }

  Widget _buildInner(double s) {
    final double r = s * 0.18;
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
          color: Colors.black, borderRadius: BorderRadius.circular(r)),
    );
  }

  Widget _buildPips(double s, int n) {
    final double r = s * 0.06;
    final double m = s * 0.22;
    final double c = s * 0.5;
    final double a = m;
    final double b = s - m;
    final List<Offset> pos;
    switch (n) {
      case 1:
        pos = [Offset(c, c)];
        break;
      case 2:
        pos = [Offset(a, a), Offset(b, b)];
        break;
      case 3:
        pos = [Offset(a, a), Offset(c, c), Offset(b, b)];
        break;
      case 4:
        pos = [Offset(a, a), Offset(b, a), Offset(a, b), Offset(b, b)];
        break;
      case 5:
        pos = [
          Offset(a, a),
          Offset(b, a),
          Offset(c, c),
          Offset(a, b),
          Offset(b, b)
        ];
        break;
      default:
        pos = [
          Offset(a, a),
          Offset(b, a),
          Offset(a, c),
          Offset(b, c),
          Offset(a, b),
          Offset(b, b),
        ];
        break;
    }
    return Stack(
      children: pos
          .map((o) => Positioned(
                left: o.dx - r,
                top: o.dy - r,
                child: Container(
                  width: r * 2,
                  height: r * 2,
                  decoration:
                      BoxDecoration(color: pipColor, shape: BoxShape.circle),
                ),
              ))
          .toList(),
    );
  }
}

class _FaceSpec {
  final int value;
  final vmath.Matrix4 transform;
  _FaceSpec(this.value, this.transform);
}

class _FaceRender {
  final int value;
  final vmath.Matrix4 transform;
  final double depth;
  _FaceRender(
      {required this.value, required this.transform, required this.depth});
}
