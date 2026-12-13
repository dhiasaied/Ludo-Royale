// Connects the pure rules engine to the 3D scene, sounds, AI, turn timer and
// saving. The UI listens to this ChangeNotifier (via Provider).

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../audio/sound_service.dart';
import '../game/ai.dart';
import '../game/constants.dart';
import '../game/engine.dart';
import '../persistence/storage.dart';
import '../render/scene.dart';
import '../ui/strings.dart';

class GameController extends ChangeNotifier {
  final LudoEngine engine;
  final Scene scene = Scene();
  final SoundService sound;
  final Storage storage;
  final Settings settings;
  final LudoAi _ai = LudoAi();
  final math.Random _rng = math.Random();

  /// True while dice or horses are animating (input is ignored).
  bool busy = false;
  bool paused = false;
  bool _disposed = false;

  /// Short status line ("no move possible", "three sixes"...).
  String? message;
  double _messageLeft = 0;

  /// Seconds left on the turn timer (null when the timer is off).
  double? timeLeft;
  static const double turnSeconds = 15;

  /// Reported once if a save fails, so the UI can warn the player.
  VoidCallback? onSaveError;
  bool _saveErrorShown = false;

  GameController({
    required this.engine,
    required this.sound,
    required this.storage,
    required this.settings,
  }) {
    scene.onHop = () => sound.play(Sfx.hoof, volume: 0.55);
    scene.reset(engine);
    scene.dice.color = engine.currentColor;
    scene.dice.value = engine.diceValue == 0 ? 6 : engine.diceValue;
  }

  /// Number of human seats (for "pass the phone" hints).
  int get humanCount =>
      engine.config.players.where((p) => p.kind == PlayerKind.human).length;

  PlayerColor get current => engine.currentColor;
  bool get isHumanTurn => !engine.currentSlot.isAi;
  bool get canRoll =>
      !busy && !paused && isHumanTurn && engine.phase == Phase.awaitingRoll;
  bool get gameOver => engine.phase == Phase.gameOver;

  /// Starts (or resumes) play.
  void start() {
    if (engine.phase == Phase.awaitingMove) {
      // Resumed mid-turn: the die was already rolled.
      _offerMoves(engine.validMoves);
    } else {
      _beginTurn();
    }
  }

  // ---------------------------------------------------------------- ticking

  /// Driven by the single ticker of the game screen.
  void tick(double dt) {
    if (_disposed) return;
    scene.dice.style = settings.diceStyle;
    scene.tick(paused ? 0 : dt);
    if (paused) return;
    if (_messageLeft > 0) {
      _messageLeft -= dt;
      if (_messageLeft <= 0) {
        message = null;
        notifyListeners();
      }
    }
    final t = timeLeft;
    if (t != null && !busy && isHumanTurn) {
      final nt = t - dt;
      if (nt <= 0) {
        timeLeft = null;
        _timeout();
      } else {
        // Only notify the UI a few times a second.
        final changed = (nt * 4).floor() != (t * 4).floor();
        timeLeft = nt;
        if (changed) notifyListeners();
      }
    }
  }

  void _say(String text, [double seconds = 1.6]) {
    message = text;
    _messageLeft = seconds;
    notifyListeners();
  }

  void _restartTimer() {
    timeLeft = settings.turnTimer && isHumanTurn ? turnSeconds : null;
  }

  void _timeout() {
    if (engine.phase == Phase.awaitingRoll) {
      rollDice(fromTimer: true);
    } else if (engine.phase == Phase.awaitingMove) {
      final m = _ai.choose(engine, engine.validMoves, AiLevel.medium);
      _doMove(m);
    }
  }

  // ---------------------------------------------------------------- turns

  void _beginTurn() {
    if (_disposed) return;
    scene.dice.color = current;
    scene.setMovable(const []);
    if (gameOver) {
      notifyListeners();
      return;
    }
    if (engine.currentSlot.isAi) {
      scene.dice.enabled = false;
      timeLeft = null;
      notifyListeners();
      _aiRoll();
    } else {
      scene.dice.enabled = true;
      _restartTimer();
      if (humanCount > 1) {
        _say(Strings.yourTurn(Strings.playerName(engine.currentSlot)), 1.4);
      }
      notifyListeners();
    }
  }

  Future<void> _aiRoll() async {
    busy = true;
    await scene.wait(0.6 + _rng.nextDouble() * 0.4);
    if (_disposed) return;
    busy = false;
    await rollDice(fromAi: true);
  }

  /// Rolls the die (tap on the die, AI, or timer).
  Future<void> rollDice({bool fromAi = false, bool fromTimer = false}) async {
    if (_disposed || busy || engine.phase != Phase.awaitingRoll) return;
    if (!fromAi && !fromTimer && (!isHumanTurn || paused)) return;
    busy = true;
    timeLeft = null;
    scene.dice.enabled = false;
    final player = current;
    final r = engine.roll();
    sound.play(Sfx.dice);
    sound.haptic(HapticKind.light);
    notifyListeners();
    await scene.rollDice(r.value, player);
    if (_disposed) return;

    if (r.threeSixes) {
      _say(Strings.threeSixes);
      await scene.wait(1.0);
      busy = false;
      _save();
      _beginTurn();
      return;
    }
    if (r.moves.isEmpty) {
      _say(Strings.noMove);
      await scene.wait(0.9);
      busy = false;
      _save();
      _beginTurn();
      return;
    }
    if (r.value == 6 && !engine.currentSlot.isAi) {
      _say(_cheer(Strings.cheersSix), 1.0);
    }
    busy = false;
    _save();
    _offerMoves(r.moves);
  }

  /// A short random encouragement from [options].
  String _cheer(List<String> options) => options[_rng.nextInt(options.length)];

  Future<void> _offerMoves(List<Move> moves) async {
    scene.dice.color = current;
    if (engine.currentSlot.isAi) {
      busy = true;
      await scene.wait(0.6 + _rng.nextDouble() * 0.4);
      if (_disposed) return;
      busy = false;
      final m = _ai.choose(engine, moves, engine.currentSlot.level);
      await _doMove(m);
      return;
    }
    scene.setMovable(moves.map((m) => m.horseId));
    if (settings.autoSingleMove && engine.distinctMoves(moves).length == 1) {
      busy = true;
      notifyListeners();
      await scene.wait(0.45);
      if (_disposed) return;
      busy = false;
      await _doMove(moves.first);
      return;
    }
    _restartTimer();
    notifyListeners();
  }

  /// Human tapped horse [id] in the 3D scene.
  void tapHorse(int id) {
    if (busy || paused || !isHumanTurn) return;
    if (engine.phase != Phase.awaitingMove) return;
    final m = engine.validMoves.where((m) => m.horseId == id);
    if (m.isEmpty) return;
    sound.play(Sfx.tap, volume: 0.6);
    _doMove(m.first);
  }

  Iterable<int> get movableHorseIds =>
      engine.phase == Phase.awaitingMove && isHumanTurn && !busy
          ? engine.validMoves.map((m) => m.horseId)
          : const [];

  Future<void> _doMove(Move m) async {
    if (_disposed || busy) return;
    final human = !engine.currentSlot.isAi;
    busy = true;
    timeLeft = null;
    scene.setMovable(const []);
    notifyListeners();

    final path = <int>[m.from];
    if (m.leavesStable) {
      path.add(0);
    } else {
      for (var p = m.from + 1; p <= m.to; p++) {
        path.add(p);
      }
    }
    final res = engine.applyMove(m);
    // Hold the victims where they stand until the capture animation.
    for (final id in m.captures) {
      scene.horses[id].busy = true;
    }
    scene.horses[m.horseId].busy = true;
    scene.layout(engine);

    await scene.animateMove(engine, m.horseId, path);
    if (_disposed) return;
    if (m.isCapture) {
      sound.play(Sfx.capture);
      sound.haptic(HapticKind.heavy);
      _say(human
          ? _cheer(Strings.cheersCapture)
          : Strings.capture(Strings.playerName(
              engine.config.slotOf(engine.horses[m.horseId].color))));
      await scene.animateCapture(m.horseId, m.captures);
    }
    if (m.reachesHome) {
      sound.play(Sfx.chime);
      sound.haptic(HapticKind.medium);
      if (human && !res.playerFinished) _say(_cheer(Strings.cheersHome), 1.4);
      await scene.animateArrival(m.horseId);
    }
    if (_disposed) return;
    scene.releaseFocus();

    if (res.playerFinished && !res.gameOver) {
      final place = engine.rankings.length;
      _say(
          Strings.finished(
              Strings.playerName(
                  engine.config.slotOf(engine.horses[m.horseId].color)),
              place),
          2.2);
      sound.play(Sfx.victory, volume: 0.7);
    }
    if (res.gameOver) {
      sound.play(Sfx.victory);
      sound.haptic(HapticKind.medium);
      await scene.wait(1.2);
      busy = false;
      await storage.clearGame();
      notifyListeners();
      return;
    }
    if (res.extraTurn && !engine.currentSlot.isAi && !m.isCapture) {
      _say(Strings.extraTurn, 1.0);
    }
    busy = false;
    _save();
    _beginTurn();
  }

  // ---------------------------------------------------------------- misc

  Future<void> _save() async {
    if (gameOver) return;
    final ok = await storage.saveGame(engine);
    if (!ok && !_saveErrorShown) {
      _saveErrorShown = true;
      onSaveError?.call();
    }
  }

  void setPaused(bool value) {
    if (paused == value || _disposed) return;
    paused = value;
    scene.paused = value;
    if (value) _save();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    scene.paused = true;
    super.dispose();
  }
}
