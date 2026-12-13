// Computer opponents. Pure Dart; works on the same Move list a human sees.

import 'dart:math';

import 'constants.dart';
import 'engine.dart';

class LudoAi {
  final Random _rng;
  LudoAi([Random? random]) : _rng = random ?? Random();

  /// Picks one of [moves] (non-empty) for the current player of [engine].
  Move choose(LudoEngine engine, List<Move> moves, AiLevel level) {
    assert(moves.isNotEmpty);
    switch (level) {
      case AiLevel.easy:
        return moves[_rng.nextInt(moves.length)];
      case AiLevel.medium:
        return _medium(engine, moves);
      case AiLevel.hard:
        return _hard(engine, moves);
    }
  }

  /// Fixed priority list:
  /// capture > reach finish > leave stable on a 6 > land on a star >
  /// move the most advanced horse.
  Move _medium(LudoEngine e, List<Move> moves) {
    final captures = moves.where((m) => m.isCapture).toList();
    if (captures.isNotEmpty) {
      // Prefer knocking out the opponent that had travelled furthest.
      captures
          .sort((a, b) => _capturedValue(e, b).compareTo(_capturedValue(e, a)));
      return captures.first;
    }
    final home = moves.where((m) => m.reachesHome);
    if (home.isNotEmpty) return home.first;
    final out = moves.where((m) => m.leavesStable);
    if (out.isNotEmpty) return out.first;
    final player = e.horses[moves.first.horseId].color;
    final safe = moves.where((m) =>
        m.to <= kLastTrackPos && isSafeAbsolute(absoluteIndex(player, m.to)));
    if (safe.isNotEmpty) return safe.first;
    final sorted = List.of(moves)..sort((a, b) => b.from.compareTo(a.from));
    return sorted.first;
  }

  int _capturedValue(LudoEngine e, Move m) =>
      m.captures.fold(0, (s, id) => s + e.horses[id].pos + 1);

  /// Scores every move and plays the best one.
  Move _hard(LudoEngine e, List<Move> moves) {
    Move? best;
    var bestScore = double.negativeInfinity;
    for (final m in moves) {
      final s = scoreMove(e, m) + _rng.nextDouble() * 0.01; // tie-break
      if (s > bestScore) {
        bestScore = s;
        best = m;
      }
    }
    return best!;
  }

  /// Heuristic value of [m]: capture gain, risk at the destination, relief
  /// from risk at the origin, progress and safety.
  double scoreMove(LudoEngine e, Move m) {
    final player = e.horses[m.horseId].color;
    var score = 0.0;

    // Capture gain grows with how far the victim had travelled.
    for (final id in m.captures) {
      score += 60 + e.horses[id].pos * 1.2;
    }
    if (m.reachesHome) score += 70;
    if (m.leavesStable) score += 45;
    if (m.from <= kLastTrackPos && m.to >= kFirstLanePos) {
      score += 35; // into the private lane: untouchable from now on
    }

    // Risk at the destination: each opponent 1..6 squares behind has about
    // a 1-in-6 chance of hitting us; losing a far-travelled horse hurts more.
    final dangerTo = e.threatsAt(player, m.to);
    score -= dangerTo * (18 + m.to * 0.5);

    // Leaving a threatened square is worth something too.
    if (m.from >= 0 && m.from <= kLastTrackPos) {
      score += e.threatsAt(player, m.from) * (14 + m.from * 0.4);
    }

    if (m.to <= kLastTrackPos && isSafeAbsolute(absoluteIndex(player, m.to))) {
      score += 20;
    }

    // Plain progress, measured in squares.
    final progress = m.leavesStable ? 1 : m.to - m.from;
    score += progress * 1.5;
    return score;
  }
}
