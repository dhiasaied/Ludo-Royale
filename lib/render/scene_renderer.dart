// Paints the 3D board scene and answers touch picking.
//
// Draw order (back to front):
//   1. solid background colour
//   2. board artwork, projected onto the y = 0 plane
//   3. static meshes (golden frame, stable platforms, fences) - cached as a
//      Picture while the camera is still
//   4. soft blob shadows and glowing halos on the ground
//   5. horses, depth sorted, one drawVertices call
//   6. stack counters and particles

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

import '../game/board_layout.dart';
import '../game/constants.dart';
import 'board_art.dart';
import 'camera.dart';
import 'horse_model.dart';
import 'mesh.dart';
import '../theme/app_theme.dart';
import 'rasterizer.dart';
import 'scene.dart';

class _StaticObj {
  final Mesh mesh;
  final Color color;
  final int layer;
  final Vector3 centre;
  _StaticObj(this.mesh, this.color, this.layer, this.centre);
}

class SceneRenderer {
  final Scene scene;
  final Camera3D camera = Camera3D();
  final Rasterizer _raster = Rasterizer();
  final ui.Picture _board = recordBoardArt();
  late final List<_StaticObj> _static = _buildStatic();
  final List<List<Color>> _coats = [
    for (final c in PlayerColor.values)
      HorseModel.coat(LudoPalette.of(c), LudoPalette.darkOf(c)),
  ];

  /// Free space to keep around the board for the HUD.
  EdgeInsets insets = EdgeInsets.zero;

  // Caches.
  ui.Picture? _staticPic;
  final Float64List _staticKey = Float64List(9);
  Size _fitSize = Size.zero;
  double _fitYaw = double.nan;
  EdgeInsets _fitInsets = EdgeInsets.zero;
  double _baseDistance = 30;

  // Flat paints (solid colours only).
  final Paint _vertPaint = Paint();
  final Paint _bgPaint = Paint()..color = AppColors.background;
  final Paint _shadowPaint = Paint()..color = LudoPalette.groundShadow;
  final Paint _haloFill = Paint();
  final Paint _haloRing = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.07;
  final Paint _particlePaint = Paint();
  final Paint _ripplePaint = Paint()..style = PaintingStyle.stroke;
  final Path _starPath = Path();
  final Float32List _p = Float32List(3);
  final Matrix4 _planeTmp = Matrix4.zero();
  final List<int> _order = List<int>.generate(16, (i) => i);
  final Float32List _depth = Float32List(16);
  final Map<int, TextPainter> _counterText = {};

  SceneRenderer(this.scene);

  // ------------------------------------------------------------ geometry

  List<_StaticObj> _buildStatic() {
    final out = <_StaticObj>[];
    void box(double x0, double y0, double z0, double x1, double y1, double z1,
        Color c, int layer) {
      out.add(_StaticObj(boxMesh(x0, y0, z0, x1, y1, z1), c, layer,
          Vector3((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)));
    }

    // Plinth under the board, the slab's sides and the frame. Only faces
    // outside the board's footprint reach below y = 0, so nothing covers the
    // board artwork. Flat shading makes tops lighter and sides darker.
    void skirt(double h, double y0, double y1, Color c) {
      out.add(_StaticObj(boxMesh(-h, y0, -h, h, y1, h, skipTop: true), c, 0,
          Vector3(0, (y0 + y1) / 2, 0)));
    }

    skirt(8.5, -1.0, -0.55, LudoPalette.plinth);
    skirt(8.15, -0.55, 0, LudoPalette.frameDark);
    const f0 = 7.5, f1 = 8.15, fy0 = 0.0, fy1 = 0.2;
    box(-f1, fy0, -f1, -f0, fy1, f1, LudoPalette.frame, 0);
    box(f0, fy0, -f1, f1, fy1, f1, LudoPalette.frame, 0);
    box(-f0, fy0, -f1, f0, fy1, -f0, LudoPalette.frame, 0);
    box(-f0, fy0, f0, f0, fy1, f1, LudoPalette.frame, 0);

    // Stables: raised platform, four spots and a little fence.
    final post = cylinderMesh(segments: 6);
    for (final c in PlayerColor.values) {
      final sc = stableCenter(c);
      final cx = sc.col - 7.0, cz = sc.row - 7.0;
      const h = 2.65; // half size
      box(cx - h, 0, cz - h, cx + h, kPlatformTop, cz + h, LudoPalette.of(c),
          0);
      for (var i = 0; i < 4; i++) {
        final s = stableSpot(c, i);
        out.add(_StaticObj(
            _scaled(
                cylinderMesh(
                    segments: 16, y0: kPlatformTop, y1: kPlatformTop + 0.03),
                0.42,
                1,
                0.42,
                s.col - 7.0,
                0,
                s.row - 7.0),
            LudoPalette.lightOf(c),
            1,
            Vector3(s.col - 7.0, kPlatformTop, s.row - 7.0)));
      }
      // Fence posts every ~0.88 units and rails on all four sides.
      const n = 6;
      for (var i = 0; i <= n; i++) {
        final t = -h + 0.12 + (2 * h - 0.24) * i / n;
        for (final p in [
          [cx + t, cz - h + 0.12],
          [cx + t, cz + h - 0.12],
          [cx - h + 0.12, cz + t],
          [cx + h - 0.12, cz + t],
        ]) {
          out.add(_StaticObj(
              _scaled(post, 0.055, 0.3, 0.055, p[0], kPlatformTop, p[1]),
              LudoPalette.fence,
              1,
              Vector3(p[0], kPlatformTop + 0.15, p[1])));
        }
      }
      const r0 = kPlatformTop + 0.2, r1 = kPlatformTop + 0.26, t = 0.035;
      final e = h - 0.12;
      box(cx - e, r0, cz - e - t, cx + e, r1, cz - e + t, LudoPalette.fence, 1);
      box(cx - e, r0, cz + e - t, cx + e, r1, cz + e + t, LudoPalette.fence, 1);
      box(cx - e - t, r0, cz - e, cx - e + t, r1, cz + e, LudoPalette.fence, 1);
      box(cx + e - t, r0, cz - e, cx + e + t, r1, cz + e, LudoPalette.fence, 1);
    }
    return out;
  }

  static Mesh _scaled(
      Mesh m, double sx, double sy, double sz, double x, double y, double z) {
    final p = Float32List.fromList(m.positions);
    for (var i = 0; i < p.length; i += 3) {
      p[i] = p[i] * sx + x;
      p[i + 1] = p[i + 1] * sy + y;
      p[i + 2] = p[i + 2] * sz + z;
    }
    return Mesh(p, m.normals, m.indices);
  }

  // ------------------------------------------------------------ camera

  static const double elevation = 50 * math.pi / 180;

  void _placeEye(double dist, double tx, double tz) {
    final ce = math.cos(elevation), se = math.sin(elevation);
    camera.target.setValues(tx, 0, tz);
    camera.eye.setValues(
      tx + math.sin(scene.yaw) * ce * dist,
      se * dist,
      tz + math.cos(scene.yaw) * ce * dist,
    );
  }

  /// Finds the camera distance at which the whole framed board fits inside
  /// the viewport minus [insets]. Narrow portrait screens pull back further.
  void _fit(Size size) {
    if (size == _fitSize && scene.yaw == _fitYaw && insets == _fitInsets) {
      return;
    }
    _fitSize = size;
    _fitYaw = scene.yaw;
    _fitInsets = insets;
    final area = insets.deflateRect(Offset.zero & size);
    var lo = 8.0, hi = 120.0;
    const corners = [
      [-8.2, 0.25, -8.2],
      [8.2, 0.25, -8.2],
      [-8.2, 0.25, 8.2],
      [8.2, 0.25, 8.2],
      [-8.5, -1.0, 8.5],
      [8.5, -1.0, 8.5],
    ];
    for (var it = 0; it < 30; it++) {
      final mid = (lo + hi) / 2;
      _placeEye(mid, 0, 0.4);
      camera.update(size.width, size.height);
      var minX = double.infinity, maxX = -double.infinity;
      var minY = double.infinity, maxY = -double.infinity;
      for (final c in corners) {
        camera.project(c[0], c[1], c[2], _p, 0);
        minX = math.min(minX, _p[0]);
        maxX = math.max(maxX, _p[0]);
        minY = math.min(minY, _p[1]);
        maxY = math.max(maxY, _p[1]);
      }
      // Fits if the board's extent is no larger than the free area (the
      // board is then centred into it below).
      final fits = (maxX - minX) <= area.width && (maxY - minY) <= area.height;
      if (fits) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    _baseDistance = hi;
  }

  void _setupCamera(Size size) {
    _fit(size);
    final dist = _baseDistance * scene.zoom;
    var tx = scene.focusX, tz = scene.focusZ;
    // Rotate the follow offset into the yawed view.
    _placeEye(dist, tx, tz);
    if (scene.shake > 0) {
      final a = scene.shake * scene.shake * 0.25;
      camera.eye.x += math.sin(scene.time * 61) * a;
      camera.eye.y += math.sin(scene.time * 47 + 1) * a;
      camera.eye.z += math.cos(scene.time * 53) * a;
    }
    camera.update(size.width, size.height);
    // Shift the projection so the board is centred in the free area.
    final dx = (insets.left - insets.right) / 2;
    final dy = (insets.top - insets.bottom) / 2;
    if (dx != 0 || dy != 0) {
      final m = camera.screen.storage;
      // screen' = T(dx,dy) * screen  (x' = x + dx * w)
      for (var c = 0; c < 4; c++) {
        m[c * 4] += dx * m[c * 4 + 3];
        m[c * 4 + 1] += dy * m[c * 4 + 3];
      }
      _shift = Offset(dx, dy);
    } else {
      _shift = Offset.zero;
    }
  }

  Offset _shift = Offset.zero;

  /// Screen position of a grid point (for HUD placement).
  Offset gridToScreen(GridPos g) {
    camera.project(g.col - 7.0, 0, g.row - 7.0, _p, 0);
    return Offset(_p[0], _p[1]);
  }

  // ------------------------------------------------------------ painting

  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    _setupCamera(size);

    // 1. Background (solid).
    canvas.drawRect(Offset.zero & size, _bgPaint);

    // 2. Board face.
    canvas.save();
    canvas.transform(camera.planeMatrix(Vector3(-7.5, 0, -7.5),
        Vector3(1 / kCellPx, 0, 0), Vector3(0, 0, 1 / kCellPx), _planeTmp));
    canvas.drawPicture(_board);
    canvas.restore();

    // 3. Static meshes, re-rasterised only when the camera moved.
    _drawStatic(canvas, size);

    // 4. Ground shadows and halos.
    _drawGround(canvas, 0);
    _drawGround(canvas, kPlatformTop);

    // 5. Horses, far to near.
    _raster.begin(camera);
    var n = 0;
    for (final h in scene.horses) {
      if (!scene.activeColors.contains(h.color)) continue;
      camera.project(h.pose.x, h.pose.y + 0.4, h.pose.z, _p, 0);
      _depth[h.id] = _p[2];
      _order[n++] = h.id;
    }
    final ids = _order.sublist(0, n)
      ..sort((a, b) => _depth[b].compareTo(_depth[a]));
    for (final id in ids) {
      final h = scene.horses[id];
      HorseModel.draw(_raster, h.pose, _coats[h.color.index]);
    }
    _raster.flush(canvas, _vertPaint);

    // 6. Overlays.
    _drawRipples(canvas);
    _drawStacks(canvas);
    _drawParticles(canvas);
  }

  void _drawStatic(Canvas canvas, Size size) {
    final e = camera.eye, t = camera.target;
    final key = [
      e.x,
      e.y,
      e.z,
      t.x,
      t.y,
      t.z,
      size.width,
      size.height,
      _shift.dx + _shift.dy * 7
    ];
    var same = _staticPic != null;
    for (var i = 0; i < 9; i++) {
      if (_staticKey[i] != key[i]) same = false;
      _staticKey[i] = key[i];
    }
    if (!same) {
      _staticPic?.dispose();
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      _raster.begin(camera);
      final objs = List.of(_static);
      final d = <_StaticObj, double>{};
      for (final o in objs) {
        camera.project(o.centre.x, o.centre.y, o.centre.z, _p, 0);
        d[o] = _p[2];
      }
      objs.sort((a, b) {
        if (a.layer != b.layer) return a.layer.compareTo(b.layer);
        return d[b]!.compareTo(d[a]!);
      });
      final ident = Matrix4.identity();
      for (final o in objs) {
        _raster.beginObject();
        _raster.addPart(o.mesh, ident, 1, 1, 1, o.color);
        _raster.endObject();
      }
      _raster.flush(c, _vertPaint);
      _staticPic = rec.endRecording();
    }
    canvas.drawPicture(_staticPic!);
  }

  void _drawGround(Canvas canvas, double y) {
    canvas.save();
    canvas.transform(camera.planeMatrix(Vector3(0, y + 0.004, 0),
        Vector3(1, 0, 0), Vector3(0, 0, 1), _planeTmp));
    for (final h in scene.horses) {
      if (!scene.activeColors.contains(h.color)) continue;
      final onPlatform = (h.pose.y - kPlatformTop).abs() < 0.05;
      if ((y > 0) != onPlatform) continue;
      final s = h.pose.scale;
      // Halo for movable horses: a flat translucent disc with a crisp ring.
      if (h.glow > 0.02) {
        final pulse = 0.94 + 0.06 * math.sin(scene.time * 4 + h.phase);
        final col = LudoPalette.of(h.color);
        _haloFill.color = col.withValues(alpha: 0.28 * h.glow);
        _haloRing.color = col.withValues(alpha: h.glow);
        final r = 0.5 * s * pulse;
        canvas.drawCircle(Offset(h.pose.x, h.pose.z), r, _haloFill);
        canvas.drawCircle(Offset(h.pose.x, h.pose.z), r, _haloRing);
      }
      // Soft flat shadow, smaller while hopping.
      final lift = h.pose.hop.clamp(0.0, 3.0);
      final k = 1 / (1 + lift * 0.8);
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(h.pose.x + 0.06, h.pose.z + 0.05),
              width: 0.66 * s * k,
              height: 0.9 * s * k),
          _shadowPaint);
    }
    canvas.restore();
  }

  void _drawStacks(Canvas canvas) {
    for (var i = 0; i < scene.stackCount; i++) {
      final st = scene.stacks[i];
      if (!camera.project(st.x, 1.05, st.z, _p, 0)) continue;
      final tp = _counterText.putIfAbsent(
          st.count,
          () => TextPainter(
                text: TextSpan(
                    text: '×${st.count}',
                    style: const TextStyle(
                        color: LudoPalette.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900)),
                textDirection: TextDirection.ltr,
              )..layout());
      final r = RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(_p[0], _p[1]),
              width: tp.width + 12,
              height: tp.height + 4),
          const Radius.circular(10));
      canvas.drawRRect(r, _particlePaint..color = AppColors.surface);
      tp.paint(canvas, Offset(_p[0] - tp.width / 2, _p[1] - tp.height / 2));
    }
  }

  /// Flat expanding rings lying on the board (capture / arrival).
  void _drawRipples(Canvas canvas) {
    final rp = scene.ripples;
    for (var k = 0; k < Ripples.max; k++) {
      final t = rp.progress(k);
      if (t < 0) continue;
      canvas.save();
      canvas.transform(camera.planeMatrix(Vector3(0, rp.y[k] + 0.01, 0),
          Vector3(1, 0, 0), Vector3(0, 0, 1), _planeTmp));
      final e = 1 - (1 - t) * (1 - t); // ease out
      _ripplePaint
        ..color = Color(rp.color[k]).withValues(alpha: 1 - t)
        ..strokeWidth = 0.12 * (1 - t) + 0.03;
      canvas.drawCircle(
          Offset(rp.x[k], rp.z[k]), 0.25 + rp.radius[k] * e, _ripplePaint);
      canvas.restore();
    }
  }

  void _drawParticles(Canvas canvas) {
    final ps = scene.particles;
    final m = camera.screen.storage;
    for (var k = 0; k < Particles.max; k++) {
      if (ps.life[k] <= 0) continue;
      if (!camera.project(ps.px[k], ps.py[k], ps.pz[k], _p, 0)) continue;
      final a = (ps.life[k] / ps.maxLife[k]).clamp(0.0, 1.0);
      // Perspective size: world size * focal scale / depth.
      final r = ps.size[k] * m[0].abs() / _p[2];
      _particlePaint.color = Color(ps.color[k]).withValues(alpha: a);
      if (ps.shape[k] == 1) {
        // Flat five-point star, spinning as it flies.
        final rr = math.max(2.5, r * 1.6);
        final c = Offset(_p[0], _p[1]);
        final rot = ps.life[k] * 6;
        _starPath.reset();
        for (var i = 0; i < 10; i++) {
          final ang = rot + i * math.pi / 5;
          final q = i.isEven ? rr : rr * 0.45;
          final x = c.dx + math.cos(ang) * q, y = c.dy + math.sin(ang) * q;
          i == 0 ? _starPath.moveTo(x, y) : _starPath.lineTo(x, y);
        }
        _starPath.close();
        canvas.drawPath(_starPath, _particlePaint);
      } else {
        canvas.drawCircle(
            Offset(_p[0], _p[1]), math.max(1.2, r), _particlePaint);
      }
    }
  }

  // ------------------------------------------------------------ picking

  /// Returns the movable horse under [p], using a ray cast against each
  /// horse's bounding sphere, falling back to the nearest projected horse
  /// within a finger-sized radius ([touchRadius] logical pixels).
  int? pick(Offset p, Iterable<int> candidates, {double touchRadius = 34}) {
    if (camera.width <= 1) return null;
    final shifted = p - _shift;
    final (origin, dir) = camera.screenRay(shifted);
    int? best;
    var bestT = double.infinity;
    for (final id in candidates) {
      final h = scene.horses[id].pose;
      final c = Vector3(h.x, h.y + 0.45 * h.scale, h.z);
      final oc = c - origin;
      final t = oc.dot(dir);
      if (t < 0) continue;
      final d2 = oc.length2 - t * t;
      final r = 0.55 * h.scale;
      if (d2 <= r * r && t < bestT) {
        bestT = t;
        best = id;
      }
    }
    if (best != null) return best;
    var bestD = touchRadius;
    for (final id in candidates) {
      final h = scene.horses[id].pose;
      camera.project(h.x, h.y + 0.4 * h.scale, h.z, _p, 0);
      final d = (Offset(_p[0], _p[1]) - p).distance;
      if (d < bestD) {
        bestD = d;
        best = id;
      }
    }
    return best;
  }
}
