// Drives a whole match through GameController + Scene (animations, AI
// delays, captures, arrivals) with a fake clock, to make sure the turn flow
// never stalls.

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_royale/audio/sound_service.dart';
import 'package:ludo_royale/game/constants.dart';
import 'package:ludo_royale/game/engine.dart';
import 'package:ludo_royale/persistence/storage.dart';
import 'package:ludo_royale/render/scene_renderer.dart';
import 'package:ludo_royale/state/game_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import 'dart:ui';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GameController> make(List<PlayerSlot> players,
      {bool quick = false}) async {
    SharedPreferences.setMockInitialValues({});
    final storage = Storage();
    await storage.init();
    return GameController(
      engine: LudoEngine(GameConfig(players: players, quickMode: quick)),
      sound: SoundService(),
      storage: storage,
      settings: Settings(),
    );
  }

  /// Ticks the controller at 60 fps until [done] or [maxSeconds].
  Future<double> run(GameController c, bool Function() done,
      {double maxSeconds = 3600}) async {
    var t = 0.0;
    while (!done() && t < maxSeconds) {
      c.tick(1 / 60);
      t += 1 / 60;
      // Let awaited futures (job completions) resolve.
      await Future<void>.delayed(Duration.zero);
    }
    return t;
  }

  test('four AI players finish a full match through the animated flow',
      () async {
    final c = await make([
      for (final col in PlayerColor.values)
        PlayerSlot(col, PlayerKind.ai, AiLevel.values[col.index % 3]),
    ], quick: true);
    c.start();
    final t = await run(c, () => c.gameOver && !c.busy);
    expect(c.gameOver, isTrue, reason: 'stalled after ${t}s');
    expect(c.engine.rankings.length, 4);
  });

  test('human turn waits for the die, then for a horse tap', () async {
    final c = await make([
      const PlayerSlot(PlayerColor.red, PlayerKind.human),
      const PlayerSlot(PlayerColor.yellow, PlayerKind.ai, AiLevel.hard),
    ]);
    c.settings.autoSingleMove = false;
    c.start();
    await run(c, () => false, maxSeconds: 0.5);
    expect(c.canRoll, isTrue);
    // Roll until a 6 offers moves.
    for (var i = 0; i < 400; i++) {
      if (c.canRoll) {
        c.rollDice(); // completes as the clock ticks below
      }
      await run(
          c,
          () =>
              c.engine.phase == Phase.awaitingMove &&
                  c.isHumanTurn &&
                  !c.busy ||
              c.canRoll,
          maxSeconds: 10);
      if (c.engine.phase == Phase.awaitingMove && c.isHumanTurn) break;
    }
    expect(c.engine.phase, Phase.awaitingMove);
    final id = c.movableHorseIds.first;
    c.tapHorse(id);
    await run(c, () => !c.busy, maxSeconds: 5);
    expect(c.engine.horses[id].pos, greaterThanOrEqualTo(0));
  });

  test('paused game does not advance', () async {
    final c = await make([
      const PlayerSlot(PlayerColor.red, PlayerKind.ai),
      const PlayerSlot(PlayerColor.blue, PlayerKind.ai),
    ]);
    c.start();
    c.setPaused(true);
    final before = c.engine.toJson().toString();
    await run(c, () => false, maxSeconds: 5);
    expect(c.engine.toJson().toString(), before);
    c.setPaused(false);
    await run(c, () => c.engine.toJson().toString() != before, maxSeconds: 5);
    expect(c.engine.toJson().toString(), isNot(before));
  });

  test('renderer paints a frame and picks a horse', () async {
    final c = await make([
      const PlayerSlot(PlayerColor.red, PlayerKind.human),
      const PlayerSlot(PlayerColor.green, PlayerKind.ai),
    ]);
    final r = SceneRenderer(c.scene);
    final rec = PictureRecorder();
    r.paint(Canvas(rec), const Size(375, 700));
    rec.endRecording();
    // Pick red horse 0 by projecting its position.
    final h = c.scene.horses[0].pose;
    final p = r.camera.projectOffset(vm.Vector3(h.x, h.y + 0.4, h.z));
    expect(r.pick(p, [0, 1, 2, 3]), 0);
  });
}
