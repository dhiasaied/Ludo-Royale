// The Ludo Royale rules engine. Pure Dart, no Flutter imports.
//
// The engine applies moves instantly and returns result objects describing
// what happened; the UI layer animates those results afterwards.

import 'dart:math';

import 'constants.dart';

/// One horse on the board.
class Horse {
  final PlayerColor color;
  final int index; // 0..3 within its colour
  int pos; // -1 stable, 0..50 track, 51..55 lane, 56 home

  Horse(this.color, this.index, [this.pos = kStablePos]);

  /// Unique id 0..15.
  int get id => color.index * kHorsesPerPlayer + index;

  bool get inStable => pos == kStablePos;
  bool get isHome => pos == kHomePos;
  bool get onTrack => pos >= 0 && pos <= kLastTrackPos;

  /// Absolute loop index, or -1 when not on the shared track.
  int get absolute => absoluteIndex(color, pos);
}

/// A seat at the table.
class PlayerSlot {
  final PlayerColor color;
  final PlayerKind kind;
  final AiLevel level;

  /// Name typed on the setup screen (null: the colour name is shown).
  final String? name;

  const PlayerSlot(this.color, this.kind,
      [this.level = AiLevel.medium, this.name]);

  bool get isAi => kind == PlayerKind.ai;

  Map<String, dynamic> toJson() => {
        'c': color.index,
        'k': kind.index,
        'l': level.index,
        if (name != null) 'n': name,
      };

  factory PlayerSlot.fromJson(Map<String, dynamic> j) => PlayerSlot(
        PlayerColor.values[j['c'] as int],
        PlayerKind.values[j['k'] as int],
        AiLevel.values[j['l'] as int],
        j['n'] as String?,
      );
}

/// Match settings chosen on the setup screen.
class GameConfig {
  /// Active seats; turn order follows [PlayerColor] order (clockwise).
  final List<PlayerSlot> players;

  /// Quick mode: one horse starts out, two horses home wins.
  final bool quickMode;

  /// Keep playing after the first winner to decide 2nd and 3rd place.
  final bool playToEnd;

  GameConfig({
    required List<PlayerSlot> players,
    this.quickMode = false,
    this.playToEnd = true,
  }) : players = (List.of(players)
          ..sort((a, b) => a.color.index.compareTo(b.color.index))) {
    if (this.players.length < 2 || this.players.length > 4) {
      throw ArgumentError('A match needs 2 to 4 players');
    }
    if (this.players.map((p) => p.color).toSet().length !=
        this.players.length) {
      throw ArgumentError('Each colour can only be used once');
    }
  }

  /// Horses a player must bring home to finish.
  int get horsesToWin => quickMode ? 2 : kHorsesPerPlayer;

  PlayerSlot slotOf(PlayerColor c) => players.firstWhere((p) => p.color == c);

  Map<String, dynamic> toJson() => {
        'players': players.map((p) => p.toJson()).toList(),
        'quick': quickMode,
        'toEnd': playToEnd,
      };

  factory GameConfig.fromJson(Map<String, dynamic> j) => GameConfig(
        players: (j['players'] as List)
            .map(
                (e) => PlayerSlot.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        quickMode: j['quick'] as bool? ?? false,
        playToEnd: j['toEnd'] as bool? ?? true,
      );
}

/// A legal move for one horse with the current die.
class Move {
  final int horseId;
  final int from;
  final int to;

  /// Ids of opponent horses sent back to their stable by this move.
  final List<int> captures;

  const Move(this.horseId, this.from, this.to, this.captures);

  bool get leavesStable => from == kStablePos;
  bool get reachesHome => to == kHomePos;
  bool get isCapture => captures.isNotEmpty;

  @override
  String toString() => 'Move(h$horseId $from->$to cap:$captures)';
}

/// Turn phases.
enum Phase { awaitingRoll, awaitingMove, gameOver }

/// Outcome of a die roll.
class RollResult {
  final PlayerColor player;
  final int value;

  /// Third six in a row: the turn is lost.
  final bool threeSixes;

  /// Legal moves; empty when the turn passed.
  final List<Move> moves;

  const RollResult(this.player, this.value, this.threeSixes, this.moves);

  bool get turnPassed => threeSixes || moves.isEmpty;
}

/// Outcome of a move.
class MoveResult {
  final Move move;
  final bool extraTurn;

  /// The mover has just brought its last required horse home.
  final bool playerFinished;
  final bool gameOver;

  const MoveResult(
      this.move, this.extraTurn, this.playerFinished, this.gameOver);
}

/// Full match state plus the rules.
class LudoEngine {
  final GameConfig config;
  final Random _rng;

  /// All 16 horses indexed by id (colours not in play simply never move).
  final List<Horse> horses = [
    for (final c in PlayerColor.values)
      for (var i = 0; i < kHorsesPerPlayer; i++) Horse(c, i),
  ];

  int _turnIndex = 0; // index into config.players
  Phase phase = Phase.awaitingRoll;
  int diceValue = 0;
  int consecutiveSixes = 0;
  List<Move> validMoves = const [];

  /// Finishing order (first = winner).
  final List<PlayerColor> rankings = [];

  LudoEngine(this.config, {Random? random}) : _rng = random ?? Random() {
    if (config.quickMode) {
      for (final p in config.players) {
        horseOf(p.color, 0).pos = 0;
      }
    }
  }

  PlayerColor get currentColor => config.players[_turnIndex].color;
  PlayerSlot get currentSlot => config.players[_turnIndex];

  Horse horseOf(PlayerColor c, int index) =>
      horses[c.index * kHorsesPerPlayer + index];

  Iterable<Horse> horsesOf(PlayerColor c) => horses.where((h) => h.color == c);

  bool isActive(PlayerColor c) => config.players.any((p) => p.color == c);

  bool hasFinished(PlayerColor c) => rankings.contains(c);

  int homeCount(PlayerColor c) => horsesOf(c).where((h) => h.isHome).length;

  /// Sum of progress (0..1) used to order unranked players on the podium.
  double progressOf(PlayerColor c) =>
      horsesOf(c).fold(0.0, (s, h) => s + (h.pos + 1) / (kHomePos + 1));

  /// Every legal move for [player] with die value [dice]. Shared by the human
  /// input layer and the AI.
  List<Move> getValidMoves(PlayerColor player, int dice) {
    final moves = <Move>[];
    if (dice < 1 || dice > 6) return moves;
    for (final h in horsesOf(player)) {
      if (h.isHome) continue;
      int to;
      if (h.inStable) {
        if (dice != 6) continue;
        to = 0;
      } else {
        to = h.pos + dice;
        if (to > kHomePos) continue; // exact roll needed to finish
      }
      moves.add(Move(h.id, h.pos, to, _capturesAt(player, to)));
    }
    return moves;
  }

  /// Opponent horses that would be captured by [player] landing on [to].
  List<int> _capturesAt(PlayerColor player, int to) {
    if (to < 0 || to > kLastTrackPos) return const [];
    final abs = absoluteIndex(player, to);
    if (isSafeAbsolute(abs)) return const [];
    final caps = <int>[];
    for (final o in horses) {
      if (o.color == player || !isActive(o.color)) continue;
      if (o.onTrack && o.absolute == abs) caps.add(o.id);
    }
    return caps;
  }

  /// Moves with distinct (from, to): two stable horses leaving are the same
  /// choice. Used by the "play a single possible move automatically" option.
  List<Move> distinctMoves(List<Move> moves) {
    final seen = <int>{};
    final out = <Move>[];
    for (final m in moves) {
      final key = m.from * 100 + m.to;
      if (seen.add(key)) out.add(m);
    }
    return out;
  }

  /// Rolls the die (or uses [forced], for tests and replays).
  RollResult roll([int? forced]) {
    if (phase != Phase.awaitingRoll) {
      throw StateError('Cannot roll during $phase');
    }
    final player = currentColor;
    final value = forced ?? _rng.nextInt(6) + 1;
    diceValue = value;
    consecutiveSixes = value == 6 ? consecutiveSixes + 1 : 0;

    if (consecutiveSixes >= 3) {
      _advanceTurn();
      return RollResult(player, value, true, const []);
    }
    final moves = getValidMoves(player, value);
    if (moves.isEmpty) {
      _advanceTurn();
      return RollResult(player, value, false, const []);
    }
    validMoves = moves;
    phase = Phase.awaitingMove;
    return RollResult(player, value, false, moves);
  }

  /// Applies [move], which must be one of [validMoves].
  MoveResult applyMove(Move move) {
    if (phase != Phase.awaitingMove) {
      throw StateError('Cannot move during $phase');
    }
    final legal = validMoves.firstWhere(
      (m) => m.horseId == move.horseId,
      orElse: () => throw ArgumentError('Illegal move $move'),
    );
    final player = currentColor;
    final horse = horses[legal.horseId];
    horse.pos = legal.to;
    for (final id in legal.captures) {
      horses[id].pos = kStablePos;
    }
    validMoves = const [];

    var finished = false;
    var over = false;
    if (legal.reachesHome && homeCount(player) >= config.horsesToWin) {
      finished = true;
      rankings.add(player);
      final remaining =
          config.players.where((p) => !hasFinished(p.color)).toList();
      if (!config.playToEnd || remaining.length <= 1) {
        // Remaining players are ranked by progress.
        remaining
            .sort((a, b) => progressOf(b.color).compareTo(progressOf(a.color)));
        rankings.addAll(remaining.map((p) => p.color));
        over = true;
      }
    }

    if (over) {
      phase = Phase.gameOver;
      return MoveResult(legal, false, finished, true);
    }

    final extra =
        !finished && (diceValue == 6 || legal.isCapture || legal.reachesHome);
    if (extra) {
      phase = Phase.awaitingRoll;
    } else {
      _advanceTurn();
    }
    return MoveResult(legal, extra, finished, false);
  }

  void _advanceTurn() {
    consecutiveSixes = 0;
    validMoves = const [];
    final n = config.players.length;
    for (var step = 1; step <= n; step++) {
      final next = (_turnIndex + step) % n;
      if (!hasFinished(config.players[next].color)) {
        _turnIndex = next;
        phase = Phase.awaitingRoll;
        return;
      }
    }
    phase = Phase.gameOver;
  }

  /// Number of opponent horses that could land on [player]'s relative square
  /// [pos] with a single roll (1..6), including horses still in their stable
  /// when [pos] is their starting square. Used by the hard AI.
  int threatsAt(PlayerColor player, int pos) {
    if (pos < 0 || pos > kLastTrackPos) return 0;
    final abs = absoluteIndex(player, pos);
    if (isSafeAbsolute(abs)) return 0;
    var n = 0;
    for (final o in horses) {
      if (o.color == player || !isActive(o.color) || hasFinished(o.color)) {
        continue;
      }
      if (o.onTrack) {
        final d = (abs - o.absolute + kTrackLength) % kTrackLength;
        // The opponent must be able to travel d squares without turning
        // into its own lane first.
        if (d >= 1 && d <= 6 && o.pos + d <= kLastTrackPos) n++;
      }
    }
    return n;
  }

  // ---------------------------------------------------------------- saving

  Map<String, dynamic> toJson() => {
        'v': 1,
        'config': config.toJson(),
        'pos': horses.map((h) => h.pos).toList(),
        'turn': _turnIndex,
        'phase': phase.index,
        'dice': diceValue,
        'sixes': consecutiveSixes,
        'rank': rankings.map((c) => c.index).toList(),
      };

  /// Restores a saved match. Throws [FormatException] on corrupted data.
  factory LudoEngine.fromJson(Map<String, dynamic> j, {Random? random}) {
    try {
      final e = LudoEngine(
          GameConfig.fromJson(Map<String, dynamic>.from(j['config'] as Map)),
          random: random);
      final pos = (j['pos'] as List).cast<int>();
      if (pos.length != e.horses.length) throw const FormatException('pos');
      for (var i = 0; i < pos.length; i++) {
        if (pos[i] < kStablePos || pos[i] > kHomePos) {
          throw const FormatException('pos range');
        }
        e.horses[i].pos = pos[i];
      }
      e._turnIndex = j['turn'] as int;
      if (e._turnIndex < 0 || e._turnIndex >= e.config.players.length) {
        throw const FormatException('turn');
      }
      e.diceValue = j['dice'] as int;
      e.consecutiveSixes = j['sixes'] as int;
      e.rankings.addAll(
          (j['rank'] as List).cast<int>().map((i) => PlayerColor.values[i]));
      e.phase = Phase.values[j['phase'] as int];
      if (e.phase == Phase.awaitingMove) {
        e.validMoves = e.getValidMoves(e.currentColor, e.diceValue);
        if (e.validMoves.isEmpty) e.phase = Phase.awaitingRoll;
      }
      return e;
    } on FormatException {
      rethrow;
    } catch (err) {
      throw FormatException('Corrupted save: $err');
    }
  }
}
