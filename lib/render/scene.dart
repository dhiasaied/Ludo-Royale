// Animated 3D scene state: horse poses, animation jobs, particles, the die
// and the camera rig. Advanced by a single Ticker (see GameView) through
// [Scene.tick]; everything here is time-based and uses easing curves.

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';

import '../game/board_layout.dart';
import '../game/constants.dart';
import '../game/engine.dart';
import '../theme/app_theme.dart';
import 'horse_model.dart';

/// Height of the raised stable platforms.
const double kPlatformTop = 0.18;

class HorseVisual {
  final int id;
  final PlayerColor color;
  final int index;
  final HorsePose pose = HorsePose();

  // Where the horse rests when no job is moving it.
  double restX = 0, restY = 0, restZ = 0, restScale = 1, restYaw = 0;
  bool busy = false; // driven by a job
  bool movable = false;
  double glow = 0; // smoothed 0..1 for halo / head lift
  final double phase; // idle animation offset
  double gallop = 0; // leg animation amplitude

  HorseVisual(this.id, this.color, this.index)
      : phase = (id * 1.37) % (2 * math.pi);

  double get groundY => pose.y;
}

/// A stack marker: several horses sharing one square.
class StackInfo {
  double x = 0, y = 0, z = 0;
  int count = 0;
}

abstract class _Job {
  final Completer<void> done = Completer<void>();

  /// Advances by [dt] seconds; returns true when finished.
  bool update(double dt);
}

class _WaitJob extends _Job {
  double left;
  _WaitJob(this.left);
  @override
  bool update(double dt) => (left -= dt) <= 0;
}

class _FnJob extends _Job {
  final double duration;
  final void Function(double t) apply; // t in 0..1
  final VoidCallback? onEnd;
  double _t = 0;
  _FnJob(this.duration, this.apply, [this.onEnd]);
  @override
  bool update(double dt) {
    _t += dt;
    final t = (_t / duration).clamp(0.0, 1.0);
    apply(t);
    if (t >= 1) {
      onEnd?.call();
      return true;
    }
    return false;
  }
}

/// Particle pool (no allocation after start-up).
class Particles {
  static const int max = 220;
  final px = Float32List(max), py = Float32List(max), pz = Float32List(max);
  final vx = Float32List(max), vy = Float32List(max), vz = Float32List(max);
  final life = Float32List(max), maxLife = Float32List(max);
  final size = Float32List(max);
  final color = Int32List(max);

  /// 0 = round dot, 1 = flat five-point star.
  final shape = Int8List(max);
  int _next = 0;
  final math.Random _rng = math.Random(7);

  void burst(double x, double y, double z, int count, List<int> colors,
      {double speed = 3,
      double up = 3,
      double lifeTime = 0.9,
      double sz = 0.09,
      bool stars = false}) {
    for (var i = 0; i < count; i++) {
      final k = _next;
      _next = (_next + 1) % max;
      final a = _rng.nextDouble() * math.pi * 2;
      final s = speed * (0.4 + _rng.nextDouble() * 0.6);
      px[k] = x;
      py[k] = y;
      pz[k] = z;
      vx[k] = math.cos(a) * s;
      vz[k] = math.sin(a) * s;
      vy[k] = up * (0.5 + _rng.nextDouble());
      maxLife[k] = life[k] = lifeTime * (0.6 + _rng.nextDouble() * 0.4);
      size[k] = sz * (0.6 + _rng.nextDouble() * 0.8);
      color[k] = colors[_rng.nextInt(colors.length)];
      shape[k] = stars && i.isEven ? 1 : 0;
    }
  }

  void update(double dt) {
    for (var k = 0; k < max; k++) {
      if (life[k] <= 0) continue;
      life[k] -= dt;
      vy[k] -= 9 * dt;
      px[k] += vx[k] * dt;
      py[k] += vy[k] * dt;
      pz[k] += vz[k] * dt;
      if (py[k] < 0.02) {
        py[k] = 0.02;
        vy[k] = -vy[k] * 0.35;
        vx[k] *= 0.7;
        vz[k] *= 0.7;
      }
    }
  }
}

/// Flat expanding rings on the board (capture and arrival effects).
class Ripples {
  static const int max = 16;
  final x = Float32List(max), y = Float32List(max), z = Float32List(max);
  final age = Float32List(max), life = Float32List(max);
  final radius = Float32List(max);
  final color = Int32List(max);
  int _next = 0;

  /// Adds [count] rings at (x, y, z), each starting [gap] seconds later.
  void emit(double px, double py, double pz, int argb,
      {int count = 3,
      double gap = 0.12,
      double lifeTime = 0.7,
      double r = 1.4}) {
    for (var i = 0; i < count; i++) {
      final k = _next;
      _next = (_next + 1) % max;
      x[k] = px;
      y[k] = py;
      z[k] = pz;
      age[k] = -gap * i;
      life[k] = lifeTime;
      radius[k] = r * (1 - i * 0.12);
      color[k] = argb;
    }
  }

  void update(double dt) {
    for (var k = 0; k < max; k++) {
      if (life[k] > 0 && age[k] < life[k]) age[k] += dt;
    }
  }

  /// 0..1 progress of ring [k], or -1 when not visible.
  double progress(int k) {
    if (life[k] <= 0 || age[k] < 0 || age[k] >= life[k]) return -1;
    return age[k] / life[k];
  }
}

/// Die animation state (drawn by DicePainter next to the active avatar).
class DiceVisual {
  int value = 6;
  bool rolling = false;
  double t = 1; // 0..1 roll progress
  double spinA = 0, spinB = 0; // remaining spin (radians)
  double bounce = 0;
  PlayerColor color = PlayerColor.red;
  bool enabled = false; // tappable (human's turn to roll)

  /// Index into [DiceStyles.all].
  int style = 0;
}

class Scene extends ChangeNotifier {
  final List<HorseVisual> horses = [
    for (final c in PlayerColor.values)
      for (var i = 0; i < kHorsesPerPlayer; i++)
        HorseVisual(c.index * kHorsesPerPlayer + i, c, i),
  ];
  final Set<PlayerColor> activeColors = {};
  final List<StackInfo> stacks = [for (var i = 0; i < 16; i++) StackInfo()];
  int stackCount = 0;

  final Particles particles = Particles();
  final Ripples ripples = Ripples();

  /// Calmer effects (no camera shake, fewer particles) when the player asked
  /// for reduced animations.
  bool calm = false;
  final DiceVisual dice = DiceVisual();
  final List<_Job> _jobs = [];
  final math.Random _rng = math.Random();

  double time = 0;
  bool paused = false;

  // Camera rig (consumed by SceneRenderer).
  int? focusHorse;
  double focusX = 0, focusZ = 0.4, zoom = 1; // smoothed
  double shake = 0;
  double yaw = 0;

  /// Called on every gallop hop (for the hoofbeat sound).
  VoidCallback? onHop;

  // ------------------------------------------------------------ set-up

  /// Places every horse at its resting spot without animation.
  void reset(LudoEngine e) {
    _jobs.clear();
    activeColors
      ..clear()
      ..addAll(e.config.players.map((p) => p.color));
    for (final h in horses) {
      h.busy = false;
      h.gallop = 0;
      h.pose
        ..rear = 0
        ..tumble = 0
        ..hop = 0;
    }
    layout(e);
    for (final h in horses) {
      h.pose
        ..x = h.restX
        ..y = h.restY
        ..z = h.restZ
        ..scale = h.restScale
        ..yaw = h.restYaw;
    }
    focusHorse = null;
    notifyListeners();
  }

  /// Computes resting positions, shrinking and circling horses that share a
  /// square, and the stack counters.
  void layout(LudoEngine e) {
    final groups = <int, List<Horse>>{};
    for (final h in e.horses) {
      if (!activeColors.contains(h.color)) continue;
      int key;
      if (h.onTrack) {
        key = h.absolute; // 0..51 shared squares
      } else if (h.pos >= kFirstLanePos && h.pos < kHomePos) {
        key = 100 + h.color.index * 10 + h.pos - kFirstLanePos;
      } else {
        key = 1000 + h.id; // stable / home spots are personal
      }
      (groups[key] ??= []).add(h);
    }
    stackCount = 0;
    for (final g in groups.values) {
      final n = g.length;
      for (var i = 0; i < n; i++) {
        final h = g[i];
        final v = horses[h.id];
        final gp = gridForPosition(h.color, h.pos, h.index);
        var x = gp.col - 7.0, z = gp.row - 7.0;
        final y = h.inStable ? kPlatformTop : 0.0;
        var scale = h.isHome ? 0.55 : (h.inStable ? 0.9 : 1.0);
        if (n > 1) {
          final a = i / n * math.pi * 2 + math.pi / 4;
          final r = n == 2 ? 0.2 : 0.25;
          x += math.cos(a) * r;
          z += math.sin(a) * r;
          scale = n == 2 ? 0.7 : 0.58;
        }
        v
          ..restX = x
          ..restY = y
          ..restZ = z
          ..restScale = scale
          ..restYaw = _restYaw(h);
      }
      if (n > 1 && stackCount < stacks.length) {
        final gp = gridForPosition(g.first.color, g.first.pos, 0);
        stacks[stackCount]
          ..x = gp.col - 7.0
          ..y = 0
          ..z = gp.row - 7.0
          ..count = n;
        stackCount++;
      }
    }
  }

  double _restYaw(Horse h) {
    final here = gridForPosition(h.color, h.pos, h.index);
    if (h.inStable) {
      final exit = gridForPosition(h.color, 0, 0);
      return HorseModel.yawTowards(here.col, here.row, exit.col, exit.row);
    }
    if (h.isHome) {
      return HorseModel.yawTowards(7, 7, here.col, here.row);
    }
    final next =
        gridForPosition(h.color, math.min(h.pos + 1, kHomePos), h.index);
    if (h.pos == kHomePos - 1) {
      return HorseModel.yawTowards(here.col, here.row, 7, 7);
    }
    return HorseModel.yawTowards(here.col, here.row, next.col, next.row);
  }

  void setMovable(Iterable<int> ids) {
    final s = ids.toSet();
    for (final h in horses) {
      h.movable = s.contains(h.id);
    }
  }

  // ------------------------------------------------------------ jobs

  Future<void> _run(_Job j) {
    _jobs.add(j);
    return j.done.future;
  }

  /// A delay that respects pause (driven by the ticker, not a Timer).
  Future<void> wait(double seconds) => _run(_WaitJob(seconds));

  /// Gallops horse [id] square by square along engine positions [path]
  /// (first element is the start position).
  Future<void> animateMove(LudoEngine e, int id, List<int> path) async {
    final v = horses[id];
    final h = e.horses[id];
    v.busy = true;
    focusHorse = id;
    for (var i = 1; i < path.length; i++) {
      final from = gridForPosition(h.color, path[i - 1], h.index);
      final to = gridForPosition(h.color, path[i], h.index);
      final x0 = v.pose.x, z0 = v.pose.z, y0 = v.pose.y;
      final s0 = v.pose.scale;
      final last = i == path.length - 1;
      // The last hop lands on the (possibly offset) resting spot.
      final x1 = last ? v.restX : to.col - 7.0;
      final z1 = last ? v.restZ : to.row - 7.0;
      final y1 = path[i] == kStablePos ? kPlatformTop : 0.0;
      final s1 = last ? v.restScale : 1.0;
      final leaving = path[i - 1] == kStablePos;
      final dur = leaving ? 0.34 : 0.15;
      final height = leaving ? 0.8 : 0.3;
      final yaw0 = v.pose.yaw;
      final yaw1 = HorseModel.yawTowards(from.col, from.row, to.col, to.row);
      final dyaw = _angleDiff(yaw0, yaw1);
      onHop?.call();
      await _run(_FnJob(dur, (t) {
        final u = Curves.easeInOut.transform(t);
        v.pose
          ..x = x0 + (x1 - x0) * u
          ..z = z0 + (z1 - z0) * u
          ..y = y0 + (y1 - y0) * u
          ..scale = s0 + (s1 - s0) * u
          ..hop = math.sin(math.pi * t) * height
          ..yaw = yaw0 + dyaw * math.min(1, t * 2.5);
        v.gallop = 1;
        v.pose.legSwing = math.sin(t * math.pi * 2) * 0.75;
      }));
    }
    v.gallop = 0;
    v.pose
      ..hop = 0
      ..legSwing = 0;
    v.busy = false;
  }

  /// Attacker rears up; the victims fly back to their stables.
  Future<void> animateCapture(int attacker, List<int> victims) async {
    final a = horses[attacker];
    a.busy = true;
    shake = calm ? 0 : 1;
    await _run(_FnJob(0.32, (t) {
      a.pose.rear = Curves.easeOut.transform(t);
    }));
    final throws = <Future<void>>[];
    for (final id in victims) {
      final v = horses[id];
      v.busy = true;
      final x0 = v.pose.x, z0 = v.pose.z, y0 = v.pose.y, s0 = v.pose.scale;
      // Flat impact: rings in the attacker's colour plus white and
      // victim-coloured stars.
      ripples.emit(x0, v.pose.y, z0, argbOf(LudoPalette.of(a.color)),
          count: calm ? 1 : 3, r: 1.3);
      particles.burst(x0, 0.5, z0, calm ? 8 : 24,
          [0xFFFFFFFF, argbOf(LudoPalette.of(v.color)), 0xFFFFC233],
          speed: 3.5, up: 4, sz: 0.12, stars: true);
      throws.add(_run(_FnJob(0.75, (t) {
        final u = Curves.easeInOut.transform(t);
        v.pose
          ..x = x0 + (v.restX - x0) * u
          ..z = z0 + (v.restZ - z0) * u
          ..y = y0 + (v.restY - y0) * u
          ..scale = s0 + (v.restScale - s0) * u
          ..hop = math.sin(math.pi * t) * 3.2
          ..tumble = t * math.pi * 4;
      }, () {
        v.pose
          ..tumble = 0
          ..hop = 0;
        v.busy = false;
      })));
    }
    await _run(_FnJob(0.3, (t) {
      a.pose.rear = 1 - Curves.easeIn.transform(t);
    }));
    await Future.wait(throws);
    a.pose.rear = 0;
    a.busy = false;
  }

  /// Celebration jump with a full spin and golden sparkles.
  Future<void> animateArrival(int id) async {
    final v = horses[id];
    v.busy = true;
    final yaw0 = v.pose.yaw;
    ripples.emit(v.pose.x, 0.02, v.pose.z, 0xFFFFC233,
        count: calm ? 1 : 3, r: 1.6, lifeTime: 0.9);
    particles.burst(v.pose.x, 0.6, v.pose.z, calm ? 12 : 36,
        [0xFFFFC233, 0xFFFFE08A, 0xFFFFFFFF, argbOf(LudoPalette.of(v.color))],
        speed: 2.2, up: 5, lifeTime: 1.2, sz: 0.13, stars: true);
    await _run(_FnJob(0.75, (t) {
      v.pose
        ..hop = math.sin(math.pi * t) * 1.1
        ..yaw = yaw0 + Curves.easeInOut.transform(t) * math.pi * 2
        ..legSwing = math.sin(t * math.pi * 4) * 0.5;
    }));
    v.pose
      ..hop = 0
      ..legSwing = 0
      ..yaw = yaw0;
    v.busy = false;
  }

  /// Spins the die for ~600 ms and settles on [value].
  Future<void> rollDice(int value, PlayerColor color) {
    dice
      ..value = value
      ..color = color
      ..rolling = true
      ..t = 0;
    final turnsA = (2 + _rng.nextInt(2)) * math.pi * 2;
    final turnsB = (1 + _rng.nextInt(2)) * math.pi * 2;
    return _run(_FnJob(0.6, (t) {
      final u = Curves.easeOutCubic.transform(t);
      dice
        ..t = t
        ..spinA = turnsA * (1 - u)
        ..spinB = turnsB * (1 - u)
        ..bounce = (math.sin(t * math.pi * 3) * (1 - t)).abs();
    }, () {
      dice
        ..rolling = false
        ..spinA = 0
        ..spinB = 0
        ..bounce = 0;
    }));
  }

  // ------------------------------------------------------------ ticking

  /// Advances the whole scene by [dt] seconds (one ticker for everything).
  void tick(double dt) {
    if (paused) return;
    dt = math.min(dt, 0.05);
    time += dt;

    for (var i = 0; i < _jobs.length; i++) {
      final j = _jobs[i];
      if (j.update(dt)) {
        _jobs.removeAt(i--);
        j.done.complete();
      }
    }

    final ease = 1 - math.exp(-dt * 10);
    for (final h in horses) {
      final p = h.pose;
      h.glow += ((h.movable ? 1.0 : 0.0) - h.glow) * (1 - math.exp(-dt * 8));
      // Idle: breathing, tail swish, a little nod; movable horses lift
      // their heads.
      p.breath = math.sin(time * 2.2 + h.phase);
      p.tailSwing = math.sin(time * 1.6 + h.phase) * 0.35 +
          (h.gallop > 0 ? math.sin(time * 20) * 0.4 : 0);
      p.headNod = math.sin(time * 1.1 + h.phase) * 0.05;
      p.headLift = h.glow;
      if (!h.busy) {
        p.x += (h.restX - p.x) * ease;
        p.y += (h.restY - p.y) * ease;
        p.z += (h.restZ - p.z) * ease;
        p.scale += (h.restScale - p.scale) * ease;
        p.yaw += _angleDiff(p.yaw, h.restYaw) * ease;
        if (h.glow > 0.05) {
          // Eager little prance on the spot.
          p.hop = (math.sin(time * 6 + h.phase)).abs() * 0.06 * h.glow;
        } else {
          p.hop *= 0.8;
        }
      }
    }

    particles.update(dt);
    ripples.update(dt);

    // Camera: follow the moving horse, then glide back to the overview.
    final f = focusHorse;
    final tx = f != null ? horses[f].pose.x * 0.75 : 0.0;
    final tz = f != null ? horses[f].pose.z * 0.75 + 0.4 : 0.4;
    final tzoom = f != null ? 0.72 : 1.0;
    final ce = 1 - math.exp(-dt * 3);
    focusX += (tx - focusX) * ce;
    focusZ += (tz - focusZ) * ce;
    zoom += (tzoom - zoom) * ce;
    shake = math.max(0, shake - dt * 2.5);

    notifyListeners();
  }

  void releaseFocus() => focusHorse = null;

  static double _angleDiff(double from, double to) {
    var d = (to - from) % (math.pi * 2);
    if (d > math.pi) d -= math.pi * 2;
    if (d < -math.pi) d += math.pi * 2;
    return d;
  }
}
