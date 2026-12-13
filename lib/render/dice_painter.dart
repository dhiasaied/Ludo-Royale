// The 3D die: a cube whose faces are drawn flat and projected with
// perspective canvas transforms, tumbling for ~600 ms before settling on the
// rolled face.

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

import 'camera.dart';
import '../theme/app_theme.dart';
import 'scene.dart';

class _Face {
  final int value;
  final Vector3 n, u, v;
  _Face(this.value, this.n, this.u, this.v);
}

class DicePainter extends CustomPainter {
  final Scene? scene;
  final DiceVisual? _fixed;
  DicePainter(Scene this.scene)
      : _fixed = null,
        super(repaint: scene);

  /// Still die for previews (e.g. the die-style picker).
  DicePainter.preview(DiceVisual dice)
      : scene = null,
        _fixed = dice;

  static final List<_Face> _faces = [
    _Face(1, Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, -1, 0)),
    _Face(6, Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, -1, 0)),
    _Face(3, Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)),
    _Face(4, Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)),
    _Face(2, Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)),
    _Face(5, Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)),
  ];

  static final Camera3D _cam = Camera3D()..fovY = 30 * math.pi / 180;
  static final Vector3 _light = Vector3(-0.4, 0.7, 0.6)..normalize();

  /// Rotation that brings the face showing [value] towards the viewer.
  static Matrix4 _align(int value) {
    switch (value) {
      case 6:
        return Matrix4.rotationY(math.pi);
      case 3:
        return Matrix4.rotationY(-math.pi / 2);
      case 4:
        return Matrix4.rotationY(math.pi / 2);
      case 2:
        return Matrix4.rotationX(math.pi / 2);
      case 5:
        return Matrix4.rotationX(-math.pi / 2);
      default:
        return Matrix4.identity();
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final d = _fixed ?? scene!.dice;
    final style = DiceStyles.of(d.style);
    _cam.eye.setValues(0, 0, 7.4);
    _cam.target.setValues(0, 0, 0);
    _cam.update(size.width, size.height);

    final rot = Matrix4.identity()
      ..translate(0.0, d.bounce * 0.7, 0.0)
      // Resting pose: almost face-on, with a sliver of the top and side.
      ..rotateX(0.14)
      ..rotateY(-0.14)
      ..rotateX(d.spinA)
      ..rotateY(d.spinB)
      ..multiply(_align(d.value));

    // Soft shadow under the die.
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(size.width / 2, size.height * 0.86),
            width: size.width * (0.5 - d.bounce * 0.12),
            height: size.height * 0.08),
        Paint()..color = LudoPalette.groundShadow);

    _drawBody(canvas, size, rot, style.faces[1]);

    final visible = <(double, _Face, Vector3, Vector3, Vector3, Vector3)>[];
    for (final f in _faces) {
      final n = rot.transformed3(f.n.clone())..sub(rot.getTranslation());
      final centre = rot.transformed3(f.n.clone());
      final toEye = _cam.eye - centre;
      if (n.dot(toEye) <= 0) continue;
      final u = rot.transformed3(f.u.clone())..sub(rot.getTranslation());
      final v = rot.transformed3(f.v.clone())..sub(rot.getTranslation());
      visible.add((toEye.length, f, n, u, v, centre));
    }
    visible.sort((a, b) => b.$1.compareTo(a.$1));

    for (final (_, f, n, u, v, centre) in visible) {
      final origin = centre - u - v;
      // Face drawn in a 200 x 200 square.
      final m = _cam.planeMatrix(origin, u * 0.01, v * 0.01);
      final light = 0.55 + 0.45 * math.max(0, n.normalized().dot(_light));
      canvas.save();
      canvas.transform(m);
      final rect = const Rect.fromLTWH(0, 0, 200, 200);
      // Flat face tint: lit faces white, others a step darker (no gradient).
      final face = light > 0.85
          ? style.faces[0]
          : light > 0.7
              ? style.faces[1]
              : style.faces[2];
      // Rounded face on a slightly darker bevel ring (two flat tones).
      final bevel = face == style.faces[0] ? style.faces[1] : style.faces[2];
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect.deflate(1), const Radius.circular(40)),
          Paint()..color = bevel);
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect.deflate(11), const Radius.circular(32)),
          Paint()..color = face);
      final pip = Paint()..color = style.pip ?? LudoPalette.darkOf(d.color);
      for (final p in _pips[f.value]!) {
        canvas.drawCircle(
            Offset(p[0] * 200, p[1] * 200), f.value == 1 ? 30 : 22, pip);
      }
      canvas.restore();
    }
  }

  /// Solid silhouette behind the faces, so the rounded face corners never
  /// show gaps: the convex hull of the cube's projected corners.
  void _drawBody(Canvas canvas, Size size, Matrix4 rot, Color fill) {
    final pts = <Offset>[
      for (final x in const [-1.0, 1.0])
        for (final y in const [-1.0, 1.0])
          for (final z in const [-1.0, 1.0])
            _cam.projectOffset(rot.transformed3(Vector3(x, y, z) * 0.86)),
    ]..sort(
        (a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy));
    List<Offset> half(Iterable<Offset> points) {
      final h = <Offset>[];
      for (final p in points) {
        while (h.length > 1 &&
            (h.last - h[h.length - 2]).dx * (p - h[h.length - 2]).dy -
                    (h.last - h[h.length - 2]).dy * (p - h[h.length - 2]).dx <=
                0) {
          h.removeLast();
        }
        h.add(p);
      }
      return h..removeLast();
    }

    final hull = [...half(pts), ...half(pts.reversed)];
    final path = Path()..addPolygon(hull, true);
    final paint = Paint()..color = fill;
    canvas.drawPath(path, paint);
    canvas.drawPath(
        path,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.shortestSide * 0.05
          ..strokeJoin = StrokeJoin.round);
  }

  static const Map<int, List<List<double>>> _pips = {
    1: [
      [.5, .5]
    ],
    2: [
      [.27, .27],
      [.73, .73]
    ],
    3: [
      [.25, .25],
      [.5, .5],
      [.75, .75]
    ],
    4: [
      [.27, .27],
      [.73, .27],
      [.27, .73],
      [.73, .73]
    ],
    5: [
      [.25, .25],
      [.75, .25],
      [.5, .5],
      [.25, .75],
      [.75, .75]
    ],
    6: [
      [.3, .25],
      [.3, .5],
      [.3, .75],
      [.7, .25],
      [.7, .5],
      [.7, .75]
    ],
  };

  @override
  bool shouldRepaint(DicePainter oldDelegate) => false;
}
