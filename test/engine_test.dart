import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_royale/ui/strings.dart';
import 'package:ludo_royale/game/ai.dart';
import 'package:ludo_royale/game/board_layout.dart';
import 'package:ludo_royale/game/constants.dart';
import 'package:ludo_royale/game/engine.dart';

LudoEngine twoPlayers({bool quick = false, bool toEnd = true}) => LudoEngine(
      GameConfig(players: const [
        PlayerSlot(PlayerColor.red, PlayerKind.human),
        PlayerSlot(PlayerColor.yellow, PlayerKind.ai),
      ], quickMode: quick, playToEnd: toEnd),
      random: Random(1),
    );

void main() {
  group('board layout', () {
    test('track has 52 unique squares, starts on the right cells', () {
      expect(mainTrack.length, 52);
      expect(mainTrack.toSet().length, 52);
      expect(mainTrack[kStartIndex[0]], const GridPos(6, 1));
      expect(mainTrack[kStartIndex[1]], const GridPos(1, 8));
      expect(mainTrack[kStartIndex[2]], const GridPos(8, 13));
      expect(mainTrack[kStartIndex[3]], const GridPos(13, 6));
    });

    test('each colour turns into its lane next to its last track square', () {
      for (final c in PlayerColor.values) {
        final last = gridForPosition(c, kLastTrackPos, 0);
        final lane = gridForPosition(c, kFirstLanePos, 0);
        final d = (last.row - lane.row).abs() + (last.col - lane.col).abs();
        expect(d, 1, reason: '$c');
      }
    });

    test('8 safe squares', () => expect(kSafeAbsolute.length, 8));
  });

  group('rules', () {
    test('a 6 is needed to leave the stable', () {
      final e = twoPlayers();
      final r = e.roll(5);
      expect(r.moves, isEmpty);
      expect(r.turnPassed, isTrue);
      expect(e.currentColor, PlayerColor.yellow);
    });

    test('a 6 brings a horse out and grants another roll', () {
      final e = twoPlayers();
      final r = e.roll(6);
      expect(r.moves.length, 4);
      final res = e.applyMove(r.moves.first);
      expect(res.extraTurn, isTrue);
      expect(e.horses[r.moves.first.horseId].pos, 0);
      expect(e.currentColor, PlayerColor.red);
    });

    test('three consecutive sixes lose the turn', () {
      final e = twoPlayers();
      e.applyMove(e.roll(6).moves.first);
      final second = e.roll(6);
      e.applyMove(second.moves.first);
      expect(e.currentColor, PlayerColor.red);
      final third = e.roll(6);
      expect(third.threeSixes, isTrue);
      expect(third.turnPassed, isTrue);
      expect(e.currentColor, PlayerColor.yellow);
      expect(e.consecutiveSixes, 0);
    });

    test('a non-six between sixes resets the counter', () {
      final e = twoPlayers();
      e.horseOf(PlayerColor.red, 0).pos = 10;
      e.applyMove(e.roll(6).moves.first);
      e.applyMove(e.roll(6).moves.first);
      expect(e.consecutiveSixes, 2);
      // A capture gives an extra roll without a six.
      e.horseOf(PlayerColor.yellow, 0).pos = 0; // yellow start = abs 26
      // put red on abs 24 (relative 24) and roll 2 -> abs 26 is safe, so use
      // a non-safe square instead: yellow at relative 1 (abs 27).
      e.horseOf(PlayerColor.yellow, 0).pos = 1;
      e.horseOf(PlayerColor.red, 1).pos = 25;
      final r = e.roll(2);
      expect(e.consecutiveSixes, 0);
      final cap = r.moves.firstWhere((m) => m.isCapture);
      expect(e.applyMove(cap).extraTurn, isTrue);
      expect(e.roll(6).threeSixes, isFalse);
    });

    test('exact roll needed to finish', () {
      final e = twoPlayers();
      final h = e.horseOf(PlayerColor.red, 0)..pos = 54;
      expect(e.getValidMoves(PlayerColor.red, 3), isEmpty);
      final r = e.roll(3);
      expect(r.turnPassed, isTrue);
      expect(h.pos, 54);
      // Back to red with exactly 2.
      e.roll(1); // yellow, no move, passes
      final ok = e.roll(2);
      expect(ok.moves.single.reachesHome, isTrue);
      final res = e.applyMove(ok.moves.single);
      expect(h.isHome, isTrue);
      expect(res.extraTurn, isTrue, reason: 'reaching home grants a roll');
    });

    test('capture sends the victim home and grants an extra turn', () {
      final e = twoPlayers();
      final red = e.horseOf(PlayerColor.red, 0)..pos = 10;
      final yellow = e.horseOf(PlayerColor.yellow, 2);
      // relative 14 for red = abs 14 = relative 40 for yellow.
      yellow.pos = 40;
      final r = e.roll(4);
      final m = r.moves.single;
      expect(m.captures, [yellow.id]);
      final res = e.applyMove(m);
      expect(yellow.pos, kStablePos);
      expect(red.pos, 14);
      expect(res.extraTurn, isTrue);
    });

    test('no capture on safe squares', () {
      final e = twoPlayers();
      e.horseOf(PlayerColor.red, 0).pos = 5;
      // abs 8 is a star; yellow relative 34 = abs (26+34)%52 = 8.
      final y = e.horseOf(PlayerColor.yellow, 0)..pos = 34;
      final r = e.roll(3);
      expect(r.moves.single.to, 8);
      expect(r.moves.single.captures, isEmpty);
      e.applyMove(r.moves.single);
      expect(y.pos, 34);
      // Also on an opponent's starting square.
      final e2 = twoPlayers();
      e2.horseOf(PlayerColor.red, 0).pos = 24;
      final y2 = e2.horseOf(PlayerColor.yellow, 0)..pos = 0; // abs 26
      final r2 = e2.roll(2);
      expect(r2.moves.single.captures, isEmpty);
      e2.applyMove(r2.moves.single);
      expect(y2.pos, 0);
    });

    test('no possible move passes the turn automatically', () {
      final e = twoPlayers();
      // All red horses home except one that needs exactly 1.
      for (var i = 0; i < 3; i++) {
        e.horseOf(PlayerColor.red, i).pos = kHomePos;
      }
      e.horseOf(PlayerColor.red, 3).pos = 55;
      for (var v = 2; v <= 5; v++) {
        expect(e.getValidMoves(PlayerColor.red, v), isEmpty);
      }
      final r = e.roll(4);
      expect(r.moves, isEmpty);
      expect(r.turnPassed, isTrue);
      expect(e.currentColor, PlayerColor.yellow);
      expect(e.phase, Phase.awaitingRoll);
    });

    test('opponents cannot be captured inside their final lane', () {
      final e = twoPlayers();
      e.horseOf(PlayerColor.yellow, 0).pos = 52;
      e.horseOf(PlayerColor.red, 0).pos = 20;
      final moves = e.getValidMoves(PlayerColor.red, 4);
      expect(moves.single.captures, isEmpty);
    });

    test('win, ranking and game over', () {
      final e = twoPlayers();
      for (var i = 0; i < 3; i++) {
        e.horseOf(PlayerColor.red, i).pos = kHomePos;
      }
      e.horseOf(PlayerColor.red, 3).pos = 50;
      final r = e.roll(6);
      final res = e.applyMove(r.moves.single);
      expect(res.playerFinished, isTrue);
      expect(res.gameOver, isTrue, reason: 'only one player left');
      expect(e.rankings, [PlayerColor.red, PlayerColor.yellow]);
      expect(e.phase, Phase.gameOver);
    });

    test('quick mode: one horse out, two home wins', () {
      final e = twoPlayers(quick: true);
      expect(e.horseOf(PlayerColor.red, 0).pos, 0);
      expect(e.horseOf(PlayerColor.yellow, 0).pos, 0);
      e.horseOf(PlayerColor.red, 0).pos = kHomePos;
      e.horseOf(PlayerColor.red, 1).pos = 53;
      final res = e.applyMove(e.roll(3).moves.firstWhere((m) => m.reachesHome));
      expect(res.playerFinished, isTrue);
      expect(e.rankings.first, PlayerColor.red);
    });

    test('save and restore round-trip', () {
      final e = twoPlayers();
      e.horseOf(PlayerColor.red, 2).pos = 17;
      e.roll(6);
      final copy = LudoEngine.fromJson(e.toJson());
      expect(copy.horseOf(PlayerColor.red, 2).pos, 17);
      expect(copy.phase, Phase.awaitingMove);
      expect(copy.validMoves.length, e.validMoves.length);
      expect(() => LudoEngine.fromJson({'bad': 1}),
          throwsA(isA<FormatException>()));
    });

    test('player names are saved, blank names fall back to the colour', () {
      final e = LudoEngine(GameConfig(players: const [
        PlayerSlot(PlayerColor.red, PlayerKind.human, AiLevel.easy, 'Sam'),
        PlayerSlot(PlayerColor.blue, PlayerKind.ai),
      ]));
      final copy = LudoEngine.fromJson(e.toJson());
      expect(Strings.playerName(copy.config.slotOf(PlayerColor.red)), 'Sam');
      expect(Strings.playerName(copy.config.slotOf(PlayerColor.blue)), 'Blue');
      expect(
          Strings.playerName(const PlayerSlot(
              PlayerColor.green, PlayerKind.human, AiLevel.easy, '   ')),
          'Green');
    });
  });

  group('ai', () {
    test('medium prefers capture', () {
      final e = twoPlayers();
      e.horseOf(PlayerColor.red, 0).pos = 10;
      e.horseOf(PlayerColor.red, 1).pos = 30;
      e.horseOf(PlayerColor.yellow, 0).pos = 40; // abs 14
      final r = e.roll(4);
      final m = LudoAi(Random(2)).choose(e, r.moves, AiLevel.medium);
      expect(m.isCapture, isTrue);
    });

    test('hard avoids landing right in front of an opponent', () {
      final e = twoPlayers();
      // Red A at 2 -> 5: 2 squares ahead of a yellow horse at abs 3.
      e.horseOf(PlayerColor.red, 0).pos = 2;
      e.horseOf(PlayerColor.red, 1).pos = 30;
      e.horseOf(PlayerColor.yellow, 0).pos = 29; // abs (26+29)%52 = 3
      final r = e.roll(3);
      final m = LudoAi(Random(3)).choose(e, r.moves, AiLevel.hard);
      expect(m.horseId, e.horseOf(PlayerColor.red, 1).id);
    });

    test('every AI level finishes a full 4-player game', () {
      for (final level in AiLevel.values) {
        final rng = Random(level.index + 7);
        final e = LudoEngine(
            GameConfig(players: [
              for (final c in PlayerColor.values)
                PlayerSlot(c, PlayerKind.ai, level)
            ]),
            random: rng);
        final ai = LudoAi(rng);
        var guard = 0;
        while (e.phase != Phase.gameOver && guard++ < 20000) {
          final r = e.roll();
          if (!r.turnPassed) e.applyMove(ai.choose(e, r.moves, level));
        }
        expect(e.phase, Phase.gameOver, reason: '$level');
        expect(e.rankings.toSet().length, 4);
      }
    });
  });
}
