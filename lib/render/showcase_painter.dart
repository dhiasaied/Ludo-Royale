// Small stand-alone 3D scenes: the prancing horses on the main menu and the
// winners' podium. Reuses the same rasterizer and horse model as the board.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

import '../game/constants.dart';
import 'camera.dart';
import 'horse_model.dart';
import 'mesh.dart';
import '../theme/app_theme.dart';
import 'rasterizer.dart';

class ShowcaseHorse {
  final PlayerColor color;
  final HorsePose pose = HorsePose();
  ShowcaseHorse(this.color);
}

class PodiumBlock {
  final double x, height, width;
  final Color color;
  final Mesh mesh;

  /// 0..1 growth of the block (the podium rises on the victory screen).
  double rise = 1;
  PodiumBlock(this.x, this.height, this.width, this.color)
      : mesh = boxMesh(
            x - width / 2, 0, -width / 2, x + width / 2, height, width / 2);
}

/// Paints [horses] (and optional podium blocks) with a fixed camera.
class ShowcasePainter extends CustomPainter {
  final List<ShowcaseHorse> horses;
  final List<PodiumBlock> blocks;
  final Listenable clock;
  final Vector3 eye;
  final Vector3 target;
  final double fov;

  ShowcasePainter({
    required this.horses,
    required this.clock,
    this.blocks = const [],
    Vector3? eye,
    Vector3? target,
    this.fov = 32,
  })  : eye = eye ?? Vector3(0, 2.2, 5.5),
        target = target ?? Vector3(0, 0.55, 0),
        super(repaint: clock);

  static final Rasterizer _raster = Rasterizer(maxTriangles: 8000);
  static final Camera3D _cam = Camera3D();
  static final Map<PlayerColor, List<Color>> _coats = {
    for (final c in PlayerColor.values)
      c: HorseModel.coat(LudoPalette.of(c), LudoPalette.darkOf(c)),
  };
  static final Paint _paint = Paint();
  static final Matrix4 _ident = Matrix4.identity();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    _cam
      ..fovY = fov * math.pi / 180
      ..eye.setFrom(eye)
      ..target.setFrom(target)
      ..update(size.width, size.height);

    // Ground shadows.
    final ground = _cam.planeMatrix(
        Vector3(0, 0.001, 0), Vector3(1, 0, 0), Vector3(0, 0, 1));
    canvas.save();
    canvas.transform(ground);
    final sh = Paint()..color = LudoPalette.groundShadow;
    for (final b in blocks) {
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(b.x + 0.1, 0.12),
              width: b.width * 1.25 * b.rise.clamp(0.0, 1.0),
              height: b.width * 1.1 * b.rise.clamp(0.0, 1.0)),
          sh);
    }
    if (blocks.isEmpty) {
      for (final h in horses) {
        final k = 1 / (1 + h.pose.hop);
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset(h.pose.x + 0.06, h.pose.z + 0.05),
                width: 0.75 * k * h.pose.scale,
                height: 1.0 * k * h.pose.scale),
            sh);
      }
    }
    canvas.restore();

    _raster.begin(_cam);
    for (final b in blocks) {
      _raster.beginObject();
      if (b.rise <= 0.001) continue;
      _raster.addPart(b.mesh, _ident, 1, b.rise, 1, b.color);
      _raster.endObject();
    }
    final sorted = List.of(horses)
      ..sort((a, b) => a.pose.z.compareTo(b.pose.z));
    for (final h in sorted) {
      HorseModel.draw(_raster, h.pose, _coats[h.color]!);
    }
    _raster.flush(canvas, _paint);
  }

  @override
  bool shouldRepaint(ShowcasePainter oldDelegate) => true;
}
