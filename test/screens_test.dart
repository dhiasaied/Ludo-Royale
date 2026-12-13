// Smoke tests: every screen builds and paints without layout errors in
// portrait and landscape phone sizes.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_royale/game/constants.dart';
import 'package:ludo_royale/game/engine.dart';
import 'package:ludo_royale/main.dart';
import 'package:ludo_royale/state/app_state.dart';
import 'package:ludo_royale/ui/game_screen.dart';
import 'package:ludo_royale/ui/podium_screen.dart';
import 'package:ludo_royale/ui/setup_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppState app;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    app = AppState();
    await app.storage.init();
  });

  Widget wrap(Widget child) => ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          locale: const Locale('en'),
          home: child,
        ),
      );

  for (final size in const [Size(360, 740), Size(800, 380)]) {
    testWidgets('screens build at $size', (tester) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ChangeNotifierProvider.value(
          value: app, child: const LudoRoyaleApp()));
      await tester.pump(const Duration(milliseconds: 100));
      // English, left-to-right interface.
      expect(find.text('Ludo Royale'), findsOneWidget);
      expect(find.text('Vs Computer'), findsOneWidget);
      expect(Directionality.of(tester.element(find.text('Vs Computer'))),
          TextDirection.ltr);

      await tester.pumpWidget(wrap(const SetupScreen(vsComputer: true)));
      await tester.pump();

      final engine = LudoEngine(GameConfig(players: const [
        PlayerSlot(PlayerColor.red, PlayerKind.human),
        PlayerSlot(PlayerColor.green, PlayerKind.ai),
        PlayerSlot(PlayerColor.yellow, PlayerKind.ai),
        PlayerSlot(PlayerColor.blue, PlayerKind.ai),
      ]));
      await tester.pumpWidget(wrap(GameScreen.create(app, engine)));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      // Tap the die area and keep the loop running a little.
      await tester.pump(const Duration(seconds: 1));

      await tester.pumpWidget(wrap(PodiumScreen(
          rankings: PlayerColor.values.toList(), config: engine.config)));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
