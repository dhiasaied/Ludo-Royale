// All user-facing English text in one place.

import '../game/constants.dart';
import '../game/engine.dart';

class Strings {
  static const appName = 'Ludo Royale';
  static const tagline = 'The Royal Horse Race';

  static const resume = 'Resume Match';
  static const vsComputer = 'Vs Computer';
  static const local = 'Local Play';
  static const vsComputerHint = 'Race the AI';
  static const localHint = 'Share one device';
  static const chooseColor = 'Choose your horses';
  static const settings = 'Settings';
  static const rules = 'Rules';
  static const play = 'Start Game';
  static const playAgain = 'Play Again';
  static const menu = 'Menu';
  static const back = 'Back';
  static const close = 'Close';
  static const cancel = 'Cancel';
  static const exit = 'Exit';
  static const pause = 'Pause';
  static const paused = 'Game Paused';
  static const continueGame = 'Resume';
  static const exitTitle = 'Leave the match?';
  static const exitBody =
      'Your match will be saved and you can resume it later from the main menu.';
  static const saveFailed = 'Could not save the match on this device.';
  static const loadFailed =
      'The saved match could not be read, so a new one will start.';

  static const setupTitle = 'Match Setup';
  static const quickMode = 'Quick Mode';
  static const quickModeHint =
      'Each player starts with one horse out. First to bring two horses home wins.';
  static const playToEnd = 'Play on for all places';
  static const playToEndHint =
      'After the first winner, the match continues to decide 2nd and 3rd place.';
  static const players = 'Players';
  static const difficulty = 'Level';
  static const human = 'Human';
  static const you = 'You';
  static const computer = 'Computer';
  static const off = 'Off';
  static const needTwo = 'Choose at least two players.';
  static const needHuman = 'Choose at least one human player.';
  static const game = 'Game';
  static const classic = 'Classic';
  static const classicHint = 'All four horses start in the stable.';
  static const quick = 'Quick';
  static const quickHint = 'One horse starts out. Two home wins.';
  static const nameHint = 'Name';
  static const options = 'Options';
  static const diceStyle = 'Die style';
  static String computers(int ai, int total) => '$ai of $total computer';
  static String countChip(int n) => '${n}P';
  static const playerCount = 'Number of players';

  static const sound = 'Sound';
  static const haptics = 'Vibration';
  static const autoMove = 'Auto-play a single possible move';
  static const turnTimer = 'Turn timer (15 seconds)';
  static const reduceMotion = 'Reduce animations';
  static const loading = 'Saddling up the horses...';
  static const yourTurnTag = 'YOUR TURN';
  static const turnTag = 'TURN';
  static const homeCount = 'Home';
  static const rematch = 'Ready for a rematch?';
  static const champion = 'Champion of Ludo Royale';

  static String congrats(String name) => 'Congratulations, $name!';

  /// Short encouragements shown during play (human players only).
  static const cheersSix = ['Lucky six!', 'Six! Go again!', 'Great roll!'];
  static const cheersCapture = ['Nice hit!', 'Back to the stable!', 'Boom!'];
  static const cheersHome = [
    'Home sweet home!',
    'Safe and sound!',
    'One more home!'
  ];
  static const cheersMove = ['Good move!', 'Keep going!', 'Nice ride!'];

  static const tapDice = 'Tap the die';
  static const pickHorse = 'Choose a horse';
  static const threeSixes = 'Three sixes in a row! Turn lost';
  static const noMove = 'No move possible';
  static const extraTurn = 'Extra roll!';
  static const thinking = 'Thinking...';

  static const first = '1st';
  static const second = '2nd';
  static const third = '3rd';
  static const winnerTitle = 'Winners';

  static String colorName(PlayerColor c) =>
      const ['Red', 'Green', 'Yellow', 'Blue'][c.index];

  static String level(AiLevel l) => const ['Easy', 'Medium', 'Hard'][l.index];

  /// The player's chosen name, or the colour name when none was typed.
  static String playerName(PlayerSlot s) {
    final n = s.name?.trim() ?? '';
    return n.isEmpty ? colorName(s.color) : n;
  }

  static String yourTurn(String name) => "$name's turn";

  static String capture(String name) => '$name knocked out a horse!';

  static String finished(String name, int place) =>
      '$name finished in ${placeName(place)} place!';

  static String placeName(int place) =>
      const ['1st', '2nd', '3rd', '4th'][(place - 1).clamp(0, 3)];

  static const rulesText = <String>[
    'Each player has four horses in their stable.',
    'You need a 6 to bring a horse out onto its starting square.',
    'Rolling a 6 gives you an extra roll, but three 6s in a row lose your turn.',
    'A horse moves clockwise by the number shown on the die.',
    "If your move ends on a square with an opponent's horse, it goes back to its stable and you roll again.",
    'Star squares are safe: no horse can be knocked out on them.',
    'Bringing a horse home also gives you an extra roll.',
    'You need the exact number to enter the finish.',
    'If no move is possible, the turn passes automatically.',
    'The first player to bring all four horses home wins. Play can continue for the next places.',
  ];
}
