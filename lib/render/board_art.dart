// Procedural artwork of the board face: cells, coloured lanes, stables,
// star squares, entry arrows and the central finish.
//
// It is recorded once into a Picture in "board pixels" (100 px per cell,
// 1500 x 1500) and later projected onto the 3D slab with a perspective
// canvas transform, so the markings stay crisp at any zoom.

import 'dart:math' as math;
import 'dart:ui';

import '../game/board_layout.dart';
import '../game/constants.dart';
import '../theme/app_theme.dart';

const double kCellPx = 100;

Picture recordBoardArt() {
  final rec = PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, 15 * kCellPx, 15 * kCellPx));
  _paintBoard(c);
  return rec.endRecording();
}

Rect _cellRect(double row, double col) =>
    Rect.fromLTWH((col) * kCellPx, (row) * kCellPx, kCellPx, kCellPx);

void _paintBoard(Canvas c) {
  final full = const Rect.fromLTWH(0, 0, 15 * kCellPx, 15 * kCellPx);
  c.drawRect(full, Paint()..color = LudoPalette.boardBase);

  final cell = Paint()..color = LudoPalette.boardCell;
  final line = Paint()
    ..color = LudoPalette.boardLine
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;

  // Shared track squares.
  for (final g in mainTrack) {
    final r = _cellRect(g.row, g.col).deflate(3);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(16)), cell);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(16)), line);
  }

  for (final color in PlayerColor.values) {
    final main = LudoPalette.of(color);
    final light = LudoPalette.lightOf(color);
    final fill = Paint()..color = main;

    // Final lane (5 squares).
    for (var i = 0; i < 5; i++) {
      final g = laneSquare(color, i);
      final r = _cellRect(g.row, g.col).deflate(3);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(16)), fill);
      // Little chevron pointing to the centre.
      _chevron(c, g, color, Paint()..color = light);
    }

    // Starting square in colour, with a star.
    final start = mainTrack[kStartIndex[color.index]];
    final sr = _cellRect(start.row, start.col).deflate(3);
    c.drawRRect(RRect.fromRectAndRadius(sr, const Radius.circular(16)), fill);
    _star(c, sr.center, 34, Paint()..color = LudoPalette.white);

    // Entry arrow on the square where the colour turns into its lane.
    final entry = mainTrack[absoluteIndex(color, kLastTrackPos)];
    _arrow(c, entry, laneSquare(color, 0), main);

    // Stable yard (mostly covered by the raised platform).
    final sc = stableCenter(color);
    final yard = Rect.fromCenter(
        center: Offset((sc.col + 0.5) * kCellPx, (sc.row + 0.5) * kCellPx),
        width: 6 * kCellPx - 10,
        height: 6 * kCellPx - 10);
    c.drawRRect(RRect.fromRectAndRadius(yard, const Radius.circular(60)), fill);
  }

  // Extra star squares (one per quarter).
  for (final abs in kSafeAbsolute) {
    if (kStartIndex.contains(abs)) continue;
    final g = mainTrack[abs];
    final r = _cellRect(g.row, g.col);
    _star(c, r.center, 36, Paint()..color = LudoPalette.gold);
    _star(
        c,
        r.center,
        36,
        Paint()
          ..color = LudoPalette.goldDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
  }

  // Finish: four triangles meeting in the middle, framed in gold.
  final centre = Offset(7.5 * kCellPx, 7.5 * kCellPx);
  final tl = Offset(6 * kCellPx, 6 * kCellPx);
  final tr = Offset(9 * kCellPx, 6 * kCellPx);
  final br = Offset(9 * kCellPx, 9 * kCellPx);
  final bl = Offset(6 * kCellPx, 9 * kCellPx);
  final tris = {
    PlayerColor.red: [tl, bl],
    PlayerColor.green: [tl, tr],
    PlayerColor.yellow: [tr, br],
    PlayerColor.blue: [bl, br],
  };
  tris.forEach((color, e) {
    final path = Path()
      ..moveTo(e[0].dx, e[0].dy)
      ..lineTo(e[1].dx, e[1].dy)
      ..lineTo(centre.dx, centre.dy)
      ..close();
    c.drawPath(path, Paint()..color = LudoPalette.of(color));
    c.drawPath(
        path,
        Paint()
          ..color = LudoPalette.boardCell
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
  });
  c.drawRect(
      Rect.fromPoints(tl, br),
      Paint()
        ..color = LudoPalette.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10);
  _star(c, centre, 42, Paint()..color = LudoPalette.boardCell);
  _star(
      c,
      centre,
      42,
      Paint()
        ..color = LudoPalette.goldDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5);

  // Outer border.
  c.drawRect(
      full.deflate(4),
      Paint()
        ..color = LudoPalette.goldDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8);
}

void _star(Canvas c, Offset o, double r, Paint p) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final rr = i.isEven ? r : r * 0.45;
    final pt = Offset(o.dx + math.cos(a) * rr, o.dy + math.sin(a) * rr);
    i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
  }
  path.close();
  c.drawPath(path, p);
}

void _arrow(Canvas c, GridPos from, GridPos to, Color color) {
  final r = _cellRect(from.row, from.col);
  final dx = to.col - from.col, dy = to.row - from.row; // unit direction
  final o = r.center;
  Offset p(double f, double s) =>
      Offset(o.dx + dx * f + -dy * s, o.dy + dy * f + dx * s);
  final path = Path()
    ..moveTo(p(36, 0).dx, p(36, 0).dy)
    ..lineTo(p(2, 30).dx, p(2, 30).dy)
    ..lineTo(p(2, 12).dx, p(2, 12).dy)
    ..lineTo(p(-34, 12).dx, p(-34, 12).dy)
    ..lineTo(p(-34, -12).dx, p(-34, -12).dy)
    ..lineTo(p(2, -12).dx, p(2, -12).dy)
    ..lineTo(p(2, -30).dx, p(2, -30).dy)
    ..close();
  c.drawPath(path, Paint()..color = color);
}

void _chevron(Canvas c, GridPos g, PlayerColor color, Paint paint) {
  // Direction towards the centre.
  final dx = (7 - g.col).sign, dy = (7 - g.row).sign;
  final o = _cellRect(g.row, g.col).center;
  Offset p(double f, double s) =>
      Offset(o.dx + dx * f + -dy * s, o.dy + dy * f + dx * s);
  final path = Path()
    ..moveTo(p(14, 0).dx, p(14, 0).dy)
    ..lineTo(p(-8, 22).dx, p(-8, 22).dy)
    ..lineTo(p(-8, 10).dx, p(-8, 10).dy)
    ..lineTo(p(4, 0).dx, p(4, 0).dy)
    ..lineTo(p(-8, -10).dx, p(-8, -10).dy)
    ..lineTo(p(-8, -22).dx, p(-8, -22).dy)
    ..close();
  c.drawPath(path, paint);
}
