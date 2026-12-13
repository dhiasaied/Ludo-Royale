// Lookup tables that turn engine positions into 15x15 grid coordinates.
//
// Grid convention: row 0 is the far (top) edge, column 0 the left edge, and a
// cell (r, c) has its centre at (r, c). Coordinates are doubles so stable and
// home spots can sit between cells.
//
// Layout (clockwise): red stable top-left, green top-right, yellow
// bottom-right, blue bottom-left.

import 'constants.dart';

/// A (possibly fractional) grid coordinate.
class GridPos {
  final double row;
  final double col;
  const GridPos(this.row, this.col);

  @override
  bool operator ==(Object other) =>
      other is GridPos && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => 'GridPos($row, $col)';
}

/// The 52 squares of the shared loop, starting at red's starting square and
/// running clockwise.
final List<GridPos> mainTrack = _buildMainTrack();

List<GridPos> _buildMainTrack() {
  final t = <GridPos>[];
  void add(int r, int c) => t.add(GridPos(r.toDouble(), c.toDouble()));
  for (var c = 1; c <= 5; c++) {
    add(6, c); // red arm, heading right
  }
  for (var r = 5; r >= 0; r--) {
    add(r, 6); // up the top arm
  }
  add(0, 7);
  for (var r = 0; r <= 5; r++) {
    add(r, 8); // down the top arm
  }
  for (var c = 9; c <= 14; c++) {
    add(6, c); // right arm
  }
  add(7, 14);
  for (var c = 14; c >= 9; c--) {
    add(8, c);
  }
  for (var r = 9; r <= 14; r++) {
    add(r, 8); // down the bottom arm
  }
  add(14, 7);
  for (var r = 14; r >= 9; r--) {
    add(r, 6);
  }
  for (var c = 5; c >= 0; c--) {
    add(8, c); // left arm
  }
  add(7, 0);
  add(6, 0);
  assert(t.length == kTrackLength);
  return t;
}

/// Unit direction (dRow, dCol) pointing from the centre towards each colour's
/// final lane.
const List<List<int>> _laneDir = [
  [0, -1], // red: lane on row 7 to the left of the centre
  [-1, 0], // green: lane on column 7 above
  [0, 1], // yellow: right
  [1, 0], // blue: below
];

/// Final-lane square [i] (0..4) of [color]; i = 0 is the outermost one.
GridPos laneSquare(PlayerColor color, int i) {
  final d = _laneDir[color.index];
  final dist = 6 - i; // 6..2 cells away from the centre
  return GridPos(7.0 + d[0] * dist, 7.0 + d[1] * dist);
}

/// Middle of each stable (corner yard) in grid coordinates.
GridPos stableCenter(PlayerColor color) {
  switch (color) {
    case PlayerColor.red:
      return const GridPos(2.5, 2.5);
    case PlayerColor.green:
      return const GridPos(2.5, 11.5);
    case PlayerColor.yellow:
      return const GridPos(11.5, 11.5);
    case PlayerColor.blue:
      return const GridPos(11.5, 2.5);
  }
}

/// One of the four starting spots inside a stable.
GridPos stableSpot(PlayerColor color, int index) {
  final c = stableCenter(color);
  final dr = index < 2 ? -1.0 : 1.0;
  final dc = index.isEven ? -1.0 : 1.0;
  return GridPos(c.row + dr, c.col + dc);
}

/// Resting place of a horse that has reached the finish: inside its colour's
/// triangle, spread sideways by index.
GridPos homeSpot(PlayerColor color, int index) {
  final d = _laneDir[color.index];
  final side = (index - 1.5) * 0.26;
  // Perpendicular of (dr, dc) is (dc, -dr).
  return GridPos(
    7.0 + d[0] * 0.62 + d[1] * side,
    7.0 + d[1] * 0.62 - d[0] * side,
  );
}

/// Grid coordinate of a horse of [color] / [horseIndex] at engine [pos].
GridPos gridForPosition(PlayerColor color, int pos, int horseIndex) {
  if (pos == kStablePos) return stableSpot(color, horseIndex);
  if (pos >= kHomePos) return homeSpot(color, horseIndex);
  if (pos >= kFirstLanePos) return laneSquare(color, pos - kFirstLanePos);
  return mainTrack[absoluteIndex(color, pos)];
}
