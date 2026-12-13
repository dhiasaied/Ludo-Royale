// Core constants of the Ludo Royale rules engine.
//
// This folder (lib/game) is pure Dart: it must never import Flutter, so the
// rules can be unit-tested and reused by the AI without any UI.

/// The four colours, listed in clockwise turn order around the board.
enum PlayerColor { red, green, yellow, blue }

/// Who controls a seat.
enum PlayerKind { human, ai }

/// Computer opponent strength.
enum AiLevel { easy, medium, hard }

/// Number of squares in the shared loop around the cross.
const int kTrackLength = 52;

/// A horse waiting in its stable.
const int kStablePos = -1;

/// Last square of the shared track, relative to the horse's own colour.
const int kLastTrackPos = 50;

/// First square of the coloured final lane (51..55).
const int kFirstLanePos = 51;

/// The finish (central triangle).
const int kHomePos = 56;

/// Horses per player.
const int kHorsesPerPlayer = 4;

/// Absolute track index (0..51) of each colour's starting square.
const List<int> kStartIndex = [0, 13, 26, 39];

/// Star squares where no capture can happen: the four starting squares plus
/// one extra star in each quarter of the loop (8 in total).
const Set<int> kSafeAbsolute = {0, 8, 13, 21, 26, 34, 39, 47};

/// Converts a relative track position (0..50) of [color] to the absolute
/// index on the shared loop (0..51). Returns -1 for positions off the loop.
int absoluteIndex(PlayerColor color, int relativePos) {
  if (relativePos < 0 || relativePos > kLastTrackPos) return -1;
  return (kStartIndex[color.index] + relativePos) % kTrackLength;
}

/// True when the absolute loop index is a star (safe) square.
bool isSafeAbsolute(int abs) => kSafeAbsolute.contains(abs);
