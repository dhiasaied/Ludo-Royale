// Procedural triangle meshes: sphere, cylinder, cone and box.
//
// Ludo Royale ships no model files; every shape is generated here once at
// start-up and reused (with per-part transforms) by all horses.

import 'dart:math' as math;
import 'dart:typed_data';

/// Indexed triangle mesh with per-vertex normals.
class Mesh {
  final Float32List positions; // x,y,z per vertex
  final Float32List normals; // unit normal per vertex
  final Uint16List indices; // 3 per triangle

  Mesh(this.positions, this.normals, this.indices);

  int get vertexCount => positions.length ~/ 3;
  int get triangleCount => indices.length ~/ 3;
}

class _Builder {
  final p = <double>[];
  final n = <double>[];
  final i = <int>[];

  int vertex(double x, double y, double z, double nx, double ny, double nz) {
    p
      ..add(x)
      ..add(y)
      ..add(z);
    final l = math.sqrt(nx * nx + ny * ny + nz * nz);
    final inv = l == 0 ? 0.0 : 1 / l;
    n
      ..add(nx * inv)
      ..add(ny * inv)
      ..add(nz * inv);
    return p.length ~/ 3 - 1;
  }

  /// Adds a triangle and makes sure it winds counter-clockwise when seen
  /// from outside (its geometric normal agrees with the vertex normals).
  void tri(int a, int b, int c) {
    double px(int k, int o) => p[k * 3 + o];
    final ux = px(b, 0) - px(a, 0),
        uy = px(b, 1) - px(a, 1),
        uz = px(b, 2) - px(a, 2);
    final vx = px(c, 0) - px(a, 0),
        vy = px(c, 1) - px(a, 1),
        vz = px(c, 2) - px(a, 2);
    final cx = uy * vz - uz * vy,
        cy = uz * vx - ux * vz,
        cz = ux * vy - uy * vx;
    if (cx * cx + cy * cy + cz * cz < 1e-14) return; // degenerate (poles)
    var ax = 0.0, ay = 0.0, az = 0.0;
    for (final k in [a, b, c]) {
      ax += n[k * 3];
      ay += n[k * 3 + 1];
      az += n[k * 3 + 2];
    }
    if (cx * ax + cy * ay + cz * az >= 0) {
      i
        ..add(a)
        ..add(b)
        ..add(c);
    } else {
      i
        ..add(a)
        ..add(c)
        ..add(b);
    }
  }

  Mesh build() => Mesh(
      Float32List.fromList(p), Float32List.fromList(n), Uint16List.fromList(i));
}

/// Unit sphere (radius 1) centred at the origin.
Mesh sphereMesh({int segments = 10, int rings = 7}) {
  final b = _Builder();
  for (var r = 0; r <= rings; r++) {
    final th = math.pi * r / rings;
    for (var s = 0; s <= segments; s++) {
      final ph = 2 * math.pi * s / segments;
      final x = math.sin(th) * math.cos(ph);
      final y = math.cos(th);
      final z = math.sin(th) * math.sin(ph);
      b.vertex(x, y, z, x, y, z);
    }
  }
  final row = segments + 1;
  for (var r = 0; r < rings; r++) {
    for (var s = 0; s < segments; s++) {
      final a = r * row + s, c = a + row;
      b.tri(a, c, a + 1);
      b.tri(a + 1, c, c + 1);
    }
  }
  return b.build();
}

/// Cylinder of radius 1 from y0 to y1, with optional flat caps.
Mesh cylinderMesh({
  int segments = 8,
  double y0 = 0,
  double y1 = 1,
  double topRadius = 1,
  bool caps = true,
}) {
  final b = _Builder();
  final side = <int>[];
  for (var s = 0; s <= segments; s++) {
    final ph = 2 * math.pi * s / segments;
    final c = math.cos(ph), sn = math.sin(ph);
    side.add(b.vertex(c, y0, sn, c, 0, sn));
    side.add(b.vertex(c * topRadius, y1, sn * topRadius, c, 0, sn));
  }
  for (var s = 0; s < segments; s++) {
    final a = side[s * 2], at = side[s * 2 + 1];
    final c = side[s * 2 + 2], ct = side[s * 2 + 3];
    b.tri(a, c, at);
    b.tri(at, c, ct);
  }
  if (caps) {
    for (final top in [false, true]) {
      final y = top ? y1 : y0;
      final r = top ? topRadius : 1.0;
      final ny = top ? 1.0 : -1.0;
      final centre = b.vertex(0, y, 0, 0, ny, 0);
      final ring = <int>[];
      for (var s = 0; s <= segments; s++) {
        final ph = 2 * math.pi * s / segments;
        ring.add(b.vertex(math.cos(ph) * r, y, math.sin(ph) * r, 0, ny, 0));
      }
      for (var s = 0; s < segments; s++) {
        b.tri(centre, ring[s], ring[s + 1]);
      }
    }
  }
  return b.build();
}

/// Cone with base radius 1 at y = 0 and apex at y = 1.
Mesh coneMesh({int segments = 6}) {
  final b = _Builder();
  final apexNy = 1.0; // slope of a 45-degree-ish cone normal
  for (var s = 0; s < segments; s++) {
    final p0 = 2 * math.pi * s / segments;
    final p1 = 2 * math.pi * (s + 1) / segments;
    final pm = (p0 + p1) / 2;
    final a = b.vertex(
        math.cos(p0), 0, math.sin(p0), math.cos(p0), apexNy * .5, math.sin(p0));
    final c = b.vertex(
        math.cos(p1), 0, math.sin(p1), math.cos(p1), apexNy * .5, math.sin(p1));
    final t = b.vertex(0, 1, 0, math.cos(pm), apexNy * .5, math.sin(pm));
    b.tri(a, c, t);
  }
  return b.build();
}

/// Axis-aligned box from (x0,y0,z0) to (x1,y1,z1). [skipTop] leaves out the
/// +Y face (used by the board slab, whose top is drawn as a flat picture).
Mesh boxMesh(double x0, double y0, double z0, double x1, double y1, double z1,
    {bool skipTop = false, bool skipBottom = true}) {
  final b = _Builder();
  void face(List<List<double>> c, double nx, double ny, double nz) {
    final v = [for (final q in c) b.vertex(q[0], q[1], q[2], nx, ny, nz)];
    b.tri(v[0], v[1], v[2]);
    b.tri(v[0], v[2], v[3]);
  }

  if (!skipTop) {
    face([
      [x0, y1, z0],
      [x1, y1, z0],
      [x1, y1, z1],
      [x0, y1, z1]
    ], 0, 1, 0);
  }
  if (!skipBottom) {
    face([
      [x0, y0, z0],
      [x1, y0, z0],
      [x1, y0, z1],
      [x0, y0, z1]
    ], 0, -1, 0);
  }
  face([
    [x0, y0, z1],
    [x1, y0, z1],
    [x1, y1, z1],
    [x0, y1, z1]
  ], 0, 0, 1);
  face([
    [x0, y0, z0],
    [x1, y0, z0],
    [x1, y1, z0],
    [x0, y1, z0]
  ], 0, 0, -1);
  face([
    [x1, y0, z0],
    [x1, y1, z0],
    [x1, y1, z1],
    [x1, y0, z1]
  ], 1, 0, 0);
  face([
    [x0, y0, z0],
    [x0, y1, z0],
    [x0, y1, z1],
    [x0, y0, z1]
  ], -1, 0, 0);
  return b.build();
}

/// Unit cube centred at the origin (for scaled parts such as the saddle).
final Mesh unitBox = boxMesh(-1, -1, -1, 1, 1, 1, skipBottom: false);
