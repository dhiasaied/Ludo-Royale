// Perspective camera, projection helpers and ray picking.
//
// World convention: y is up, the board top is the plane y = 0, and grid cell
// (row, col) sits at x = col - 7, z = row - 7 (see gridToWorld).

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';

import '../game/board_layout.dart';

/// Converts grid coordinates (row, col) to a world position on the board.
Vector3 gridToWorld(double row, double col, [double y = 0]) =>
    Vector3(col - 7.0, y, row - 7.0);

/// Same as [gridToWorld] for a [GridPos].
Vector3 gridPosToWorld(GridPos g, [double y = 0]) =>
    gridToWorld(g.row, g.col, y);

class Camera3D {
  final Matrix4 view = Matrix4.identity();
  final Matrix4 proj = Matrix4.identity();
  final Matrix4 viewProj = Matrix4.identity();

  /// viewport * proj * view: maps world points straight to screen pixels
  /// (after the divide by w).
  final Matrix4 screen = Matrix4.identity();
  final Matrix4 _invViewProj = Matrix4.identity();
  final Matrix4 _viewport = Matrix4.identity();

  final Vector3 eye = Vector3(0, 20, 20);
  final Vector3 target = Vector3.zero();
  double width = 1, height = 1;
  double fovY = 40 * math.pi / 180;

  /// Recomputes every matrix. Call after changing [eye], [target] or size.
  void update(double w, double h) {
    width = math.max(1, w);
    height = math.max(1, h);
    setViewMatrix(view, eye, target, Vector3(0, 1, 0));
    setPerspectiveMatrix(proj, fovY, width / height, 0.5, 200);
    viewProj
      ..setFrom(proj)
      ..multiply(view);
    _viewport.setValues(
      width / 2, 0, 0, 0, // column 0
      0, -height / 2, 0, 0, // column 1
      0, 0, 1, 0, // column 2
      width / 2, height / 2, 0, 1, // column 3
    );
    screen
      ..setFrom(_viewport)
      ..multiply(viewProj);
    _invViewProj.copyInverse(viewProj);
  }

  /// Projects a world point; writes screen x, y and depth (w) to
  /// out[o], out[o+1], out[o+2]. Returns false when behind the camera.
  bool project(double x, double y, double z, Float32List out, int o) {
    final m = screen.storage;
    final w = m[3] * x + m[7] * y + m[11] * z + m[15];
    if (w <= 0.01) return false;
    out[o] = (m[0] * x + m[4] * y + m[8] * z + m[12]) / w;
    out[o + 1] = (m[1] * x + m[5] * y + m[9] * z + m[13]) / w;
    out[o + 2] = w;
    return true;
  }

  /// Convenience projection returning an [Offset] (allocates; not for hot
  /// loops).
  Offset projectOffset(Vector3 p) {
    final tmp = Float32List(3);
    project(p.x, p.y, p.z, tmp, 0);
    return Offset(tmp[0], tmp[1]);
  }

  /// Matrix for `canvas.transform` that maps 2D drawing coordinates (u, v)
  /// onto the 3D plane `origin + u * uAxis + v * vAxis`. Skia applies the
  /// perspective divide, so flat artwork lands correctly on the 3D board.
  Float64List planeMatrix(Vector3 origin, Vector3 uAxis, Vector3 vAxis,
      [Matrix4? out]) {
    final n = uAxis.cross(vAxis);
    final basis = Matrix4(
      uAxis.x, uAxis.y, uAxis.z, 0, //
      vAxis.x, vAxis.y, vAxis.z, 0,
      n.x, n.y, n.z, 0,
      origin.x, origin.y, origin.z, 1,
    );
    final m = (out ?? Matrix4.zero())
      ..setFrom(screen)
      ..multiply(basis);
    return m.storage;
  }

  /// World-space ray through screen point [p] (origin, unit direction).
  (Vector3, Vector3) screenRay(Offset p) {
    final nx = p.dx / width * 2 - 1;
    final ny = 1 - p.dy / height * 2;
    final near = _invViewProj.transform(Vector4(nx, ny, -1, 1));
    final far = _invViewProj.transform(Vector4(nx, ny, 1, 1));
    final a = Vector3(near.x / near.w, near.y / near.w, near.z / near.w);
    final b = Vector3(far.x / far.w, far.y / far.w, far.z / far.w);
    return (a, (b - a)..normalize());
  }
}
