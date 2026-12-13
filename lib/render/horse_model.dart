// The cartoon horse, assembled from spheres, cylinders, cones and boxes.
//
// Local space: y up, the horse faces +z, hooves touch y = 0. A horse is
// about 1.0 unit tall (one board cell is 1 unit wide).
//
// Parts belong to animation groups (body, head, four legs, tail); each group
// has a pivot so the poser can nod the head, swing the legs and wag the tail.

import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';

import '../theme/app_theme.dart';
import 'mesh.dart';
import 'rasterizer.dart';

enum _Slot { body, dark, gold, white, pupil, snout, hoof }

enum _Group { root, head, legFL, legFR, legBL, legBR, tail }

class _Part {
  final Mesh mesh;
  final _Slot slot;
  final _Group group;
  final Vector3 offset; // relative to the group pivot
  final Matrix4 rot; // fixed local rotation
  final Vector3 scale;
  final bool breathes;
  _Part(this.mesh, this.slot, this.group, this.offset, this.scale,
      {Matrix4? rot, this.breathes = false})
      : rot = rot ?? Matrix4.identity();
}

/// Everything the poser needs to draw one horse this frame.
class HorsePose {
  double x = 0, y = 0, z = 0; // ground position (world)
  double yaw = 0; // radians, 0 = facing +z
  double scale = 1;
  double hop = 0; // extra height
  double legSwing = 0; // radians, + = front legs forward
  double headLift = 0; // 0..1
  double headNod = 0; // radians
  double tailSwing = 0; // radians
  double rear = 0; // 0..1 (standing on hind legs)
  double tumble = 0; // radians around the body x axis (when thrown)
  double breath = 0; // -1..1
}

class HorseModel {
  static final Mesh _sphere = sphereMesh(segments: 10, rings: 7);
  static final Mesh _smallSphere = sphereMesh(segments: 6, rings: 4);
  static final Mesh _leg =
      cylinderMesh(segments: 6, y0: -0.34, y1: 0, topRadius: 1.1);
  static final Mesh _hoof = cylinderMesh(segments: 6, y0: -0.40, y1: -0.32);
  static final Mesh _neck =
      cylinderMesh(segments: 8, y0: 0, y1: 1, topRadius: 0.85, caps: false);
  static final Mesh _cone = coneMesh(segments: 5);

  static final List<_Part> _parts = _build();

  static final Map<_Group, Vector3> _pivots = {
    _Group.root: Vector3.zero(),
    _Group.head: Vector3(0, 0.62, 0.24),
    _Group.legFL: Vector3(-0.15, 0.40, 0.2),
    _Group.legFR: Vector3(0.15, 0.40, 0.2),
    _Group.legBL: Vector3(-0.15, 0.40, -0.2),
    _Group.legBR: Vector3(0.15, 0.40, -0.2),
    _Group.tail: Vector3(0, 0.6, -0.36),
  };

  static List<_Part> _build() {
    Matrix4 rx(double a) => Matrix4.rotationX(a);
    final parts = <_Part>[
      // Plump body.
      _Part(_sphere, _Slot.body, _Group.root, Vector3(0, 0.5, 0),
          Vector3(0.3, 0.25, 0.4),
          breathes: true),
      // Golden saddle and its little blanket.
      _Part(unitBox, _Slot.gold, _Group.root, Vector3(0, 0.735, -0.03),
          Vector3(0.17, 0.035, 0.14)),
      _Part(_smallSphere, _Slot.gold, _Group.root, Vector3(0, 0.78, 0.09),
          Vector3(0.05, 0.05, 0.05)),
      // Neck, head, snout.
      _Part(_neck, _Slot.body, _Group.head, Vector3(0, 0, 0),
          Vector3(0.13, 0.32, 0.13),
          rot: rx(0.6)),
      _Part(_sphere, _Slot.body, _Group.head, Vector3(0, 0.31, 0.22),
          Vector3(0.2, 0.19, 0.25)),
      _Part(_sphere, _Slot.snout, _Group.head, Vector3(0, 0.25, 0.41),
          Vector3(0.15, 0.12, 0.13)),
      // Big friendly eyes.
      for (final sx in [-1.0, 1.0]) ...[
        _Part(_smallSphere, _Slot.white, _Group.head,
            Vector3(0.12 * sx, 0.37, 0.36), Vector3(0.075, 0.08, 0.06)),
        _Part(_smallSphere, _Slot.pupil, _Group.head,
            Vector3(0.145 * sx, 0.38, 0.405), Vector3(0.04, 0.045, 0.03)),
        // Ears.
        _Part(_cone, _Slot.body, _Group.head, Vector3(0.09 * sx, 0.45, 0.16),
            Vector3(0.06, 0.15, 0.05),
            rot: Matrix4.rotationZ(-0.25 * sx)),
      ],
      // Mane along the back of the neck plus a forelock tuft.
      _Part(_sphere, _Slot.dark, _Group.head, Vector3(0, 0.12, -0.04),
          Vector3(0.06, 0.11, 0.08)),
      _Part(_sphere, _Slot.dark, _Group.head, Vector3(0, 0.21, 0.02),
          Vector3(0.06, 0.11, 0.08)),
      _Part(_sphere, _Slot.dark, _Group.head, Vector3(0, 0.3, 0.07),
          Vector3(0.06, 0.1, 0.08)),
      _Part(_sphere, _Slot.dark, _Group.head, Vector3(0, 0.48, 0.2),
          Vector3(0.07, 0.06, 0.08)),
      // Legs and hooves.
      for (final g in [
        _Group.legFL,
        _Group.legFR,
        _Group.legBL,
        _Group.legBR
      ]) ...[
        _Part(_leg, _Slot.body, g, Vector3.zero(), Vector3(0.075, 1, 0.075)),
        _Part(_hoof, _Slot.hoof, g, Vector3.zero(), Vector3(0.085, 1, 0.085)),
      ],
      // Fluffy tail.
      _Part(_sphere, _Slot.dark, _Group.tail, Vector3(0, -0.14, -0.11),
          Vector3(0.08, 0.2, 0.08),
          rot: rx(0.69)),
    ];
    return parts;
  }

  // Scratch matrices reused every frame.
  static final Matrix4 _root = Matrix4.identity();
  static final Matrix4 _group = Matrix4.identity();
  static final Matrix4 _part = Matrix4.identity();
  static final Matrix4 _tmp = Matrix4.identity();
  static final Map<_Group, Matrix4> _groupMats = {
    for (final g in _Group.values) g: Matrix4.identity(),
  };

  /// Colour table for one coat (indexed by _Slot). Build once per colour.
  static List<Color> coat(Color body, Color dark) => [
        body,
        dark,
        LudoPalette.saddle,
        LudoPalette.eyeWhite,
        LudoPalette.pupil,
        Color.lerp(body, LudoPalette.white, 0.35)!,
        LudoPalette.hoof,
      ];

  /// Draws one horse with a colour table from [coat].
  static void draw(Rasterizer r, HorsePose p, List<Color> colors) {
    // Root: position, heading, rearing (pivot at the hind hooves), tumbling.
    _root
      ..setIdentity()
      ..translate(p.x, p.y + p.hop, p.z)
      ..rotateY(p.yaw)
      ..scale(p.scale, p.scale, p.scale);
    if (p.rear > 0) {
      _root
        ..translate(0.0, 0.0, -0.22)
        ..rotateX(-0.75 * p.rear)
        ..translate(0.0, 0.0, 0.22);
    }
    if (p.tumble != 0) {
      _root
        ..translate(0.0, 0.5, 0.0)
        ..rotateX(p.tumble)
        ..translate(0.0, -0.5, 0.0);
    }

    for (final g in _Group.values) {
      final piv = _pivots[g]!;
      final m = _groupMats[g]!
        ..setFrom(_root)
        ..translate(piv.x, piv.y, piv.z);
      switch (g) {
        case _Group.head:
          m.rotateX(-0.45 * p.headLift + p.headNod);
          break;
        case _Group.legFL:
        case _Group.legBR:
          m.rotateX(p.legSwing);
          break;
        case _Group.legFR:
        case _Group.legBL:
          m.rotateX(-p.legSwing);
          break;
        case _Group.tail:
          m.rotateY(p.tailSwing);
          m.rotateX(-0.25 * p.rear);
          break;
        case _Group.root:
          break;
      }
    }

    r.beginObject();
    final breathe = 1 + 0.025 * p.breath;
    for (final part in _parts) {
      _group.setFrom(_groupMats[part.group]!);
      _part
        ..setFrom(_group)
        ..translate(part.offset.x, part.offset.y, part.offset.z);
      _tmp
        ..setFrom(_part)
        ..multiply(part.rot);
      final sy = part.breathes ? part.scale.y * breathe : part.scale.y;
      r.addPart(part.mesh, _tmp, part.scale.x, sy, part.scale.z,
          colors[part.slot.index]);
    }
    r.endObject();
  }

  /// Approximate radius of a horse (for picking and shadows).
  static const double radius = 0.5;

  /// Facing angle for moving from (x0, z0) to (x1, z1).
  static double yawTowards(double x0, double z0, double x1, double z1) =>
      math.atan2(x1 - x0, z1 - z0);
}
