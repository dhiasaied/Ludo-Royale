// A small software 3D pipeline drawn with Flutter's Canvas.drawVertices.
//
// Flat design: every triangle gets ONE solid colour (no per-vertex colour
// interpolation, no glossy highlight). The colour comes from the face normal
// and is snapped to a few light bands, so tops read lighter and sides darker
// while each face stays a single flat tint.
//
// Each object (a horse, a podium block, the static board pieces) is
// transformed, projected, back-face culled and depth sorted (painter's
// algorithm), then appended to a frame buffer drawn in one drawVertices call.
// All buffers are preallocated: no per-frame allocation in the hot loop
// besides the Vertices wrapper itself.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';

import 'camera.dart';
import 'mesh.dart';

class Rasterizer {
  final int maxTriangles;
  final int maxObjectVertices;
  final int maxObjectTriangles;

  // Frame output.
  late final Float32List _outPos = Float32List(maxTriangles * 6);
  late final Int32List _outCol = Int32List(maxTriangles * 3);
  int _outTris = 0;

  // Per-object scratch.
  late final Float32List _vx = Float32List(maxObjectVertices * 3); // screen
  late final Float32List _wpos = Float32List(maxObjectVertices * 3); // world
  int _vCount = 0;
  late final Int32List _tri = Int32List(maxObjectTriangles * 3);
  late final Int32List _triCol = Int32List(maxObjectTriangles);
  late final Float32List _triDepth = Float32List(maxObjectTriangles);
  late final Int32List _order = Int32List(maxObjectTriangles);
  int _tCount = 0;
  int _cmp(int a, int b) => _triDepth[b].compareTo(_triDepth[a]);

  /// Direction towards the key light (upper left, slightly in front).
  final Vector3 lightDir = Vector3(-0.45, 0.85, 0.4)..normalize();

  /// Flat light bands, darkest to lightest (multipliers of the base colour).
  static const List<double> bands = [0.66, 0.78, 0.9, 1.0];

  Camera3D? _cam;

  Rasterizer({
    this.maxTriangles = 20000,
    this.maxObjectVertices = 4000,
    this.maxObjectTriangles = 6000,
  });

  int get triangleCount => _outTris;

  /// Starts a new frame with [cam].
  void begin(Camera3D cam) {
    _cam = cam;
    _outTris = 0;
  }

  void beginObject() {
    _vCount = 0;
    _tCount = 0;
  }

  /// Adds [mesh] transformed by the rigid (rotation + translation + uniform
  /// scale) matrix [m], after a non-uniform local scale (sx, sy, sz), in the
  /// flat base [color].
  void addPart(
      Mesh mesh, Matrix4 m, double sx, double sy, double sz, Color color) {
    final cam = _cam!;
    final s = m.storage;
    final pos = mesh.positions;
    final nv = mesh.vertexCount;
    if (_vCount + nv > maxObjectVertices) return;
    final base = _vCount;
    for (var i = 0; i < nv; i++) {
      final px = pos[i * 3] * sx,
          py = pos[i * 3 + 1] * sy,
          pz = pos[i * 3 + 2] * sz;
      final wx = s[0] * px + s[4] * py + s[8] * pz + s[12];
      final wy = s[1] * px + s[5] * py + s[9] * pz + s[13];
      final wz = s[2] * px + s[6] * py + s[10] * pz + s[14];
      final k = base + i;
      _wpos[k * 3] = wx;
      _wpos[k * 3 + 1] = wy;
      _wpos[k * 3 + 2] = wz;
      if (!cam.project(wx, wy, wz, _vx, k * 3)) {
        _vx[k * 3 + 2] = -1; // behind the camera
      }
    }
    _vCount += nv;

    final cr = color.r * 255, cg = color.g * 255, cb = color.b * 255;
    final lx = lightDir.x, ly = lightDir.y, lz = lightDir.z;
    final idx = mesh.indices;
    final nt = mesh.triangleCount;
    for (var t = 0; t < nt; t++) {
      if (_tCount >= maxObjectTriangles) break;
      final a = base + idx[t * 3],
          b = base + idx[t * 3 + 1],
          c = base + idx[t * 3 + 2];
      final wa = _vx[a * 3 + 2], wb = _vx[b * 3 + 2], wc = _vx[c * 3 + 2];
      if (wa < 0 || wb < 0 || wc < 0) continue;
      // Back-face culling in screen space (front faces wind clockwise once
      // y points down).
      final ax = _vx[a * 3], ay = _vx[a * 3 + 1];
      final area = (_vx[b * 3] - ax) * (_vx[c * 3 + 1] - ay) -
          (_vx[c * 3] - ax) * (_vx[b * 3 + 1] - ay);
      if (area >= 0) continue;

      // Face normal from world positions (meshes wind outward).
      final ux = _wpos[b * 3] - _wpos[a * 3];
      final uy = _wpos[b * 3 + 1] - _wpos[a * 3 + 1];
      final uz = _wpos[b * 3 + 2] - _wpos[a * 3 + 2];
      final vx = _wpos[c * 3] - _wpos[a * 3];
      final vy = _wpos[c * 3 + 1] - _wpos[a * 3 + 1];
      final vz = _wpos[c * 3 + 2] - _wpos[a * 3 + 2];
      var nx = uy * vz - uz * vy,
          ny = uz * vx - ux * vz,
          nz = ux * vy - uy * vx;
      final l = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (l > 0) {
        nx /= l;
        ny /= l;
        nz /= l;
      }

      _tri[_tCount * 3] = a;
      _tri[_tCount * 3 + 1] = b;
      _tri[_tCount * 3 + 2] = c;
      _triCol[_tCount] = _flat(cr, cg, cb, nx * lx + ny * ly + nz * lz, ny);
      _triDepth[_tCount] = wa + wb + wc;
      _order[_tCount] = _tCount;
      _tCount++;
    }
  }

  /// Snaps the face's lighting to one of [bands] and returns a solid ARGB.
  int _flat(double r, double g, double b, double nDotL, double ny) {
    final v = math.max(0.0, nDotL) * 0.75 + math.max(0.0, ny) * 0.25;
    final band = v > 0.72
        ? 3
        : v > 0.45
            ? 2
            : v > 0.2
                ? 1
                : 0;
    final k = bands[band];
    final ri = (r * k).round().clamp(0, 255);
    final gi = (g * k).round().clamp(0, 255);
    final bi = (b * k).round().clamp(0, 255);
    return 0xFF000000 | (ri << 16) | (gi << 8) | bi;
  }

  /// Depth-sorts the current object's triangles and appends them to the frame.
  void endObject() {
    if (_tCount == 0) return;
    final order = Int32List.sublistView(_order, 0, _tCount);
    order.sort(_cmp);
    for (var i = 0; i < _tCount; i++) {
      if (_outTris >= maxTriangles) break;
      final t = order[i];
      final o = _outTris * 6, oc = _outTris * 3;
      final col = _triCol[t];
      for (var k = 0; k < 3; k++) {
        final v = _tri[t * 3 + k];
        _outPos[o + k * 2] = _vx[v * 3];
        _outPos[o + k * 2 + 1] = _vx[v * 3 + 1];
        _outCol[oc + k] = col; // same colour on all three corners: flat face
      }
      _outTris++;
    }
  }

  /// Draws everything appended since [begin] (or since the last flush).
  void flush(Canvas canvas, Paint paint) {
    if (_outTris == 0) return;
    final v = Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_outPos, 0, _outTris * 6),
      colors: Int32List.sublistView(_outCol, 0, _outTris * 3),
    );
    canvas.drawVertices(v, BlendMode.dst, paint);
    v.dispose();
    _outTris = 0;
  }
}
