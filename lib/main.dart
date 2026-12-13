// Ludo Royale - a 3D horse-racing Ludo game, fully offline.
//
// Folders:
//   lib/game        pure Dart rules engine + AI (no Flutter imports)
//   lib/render      procedural meshes, software 3D renderer, scene animation
//   lib/audio       runtime sound synthesis + playback
//   lib/persistence settings and saved match (shared_preferences)
//   lib/state       controllers bridging the engine and the UI (Provider)
//   lib/ui          English screens and widgets (left-to-right)

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'state/app_state.dart';
import 'ui/home_screen.dart';
import 'ui/strings.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Portrait first, landscape also supported.
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final app = AppState();
  await app.init();
  runApp(
      ChangeNotifierProvider.value(value: app, child: const LudoRoyaleApp()));
}

class LudoRoyaleApp extends StatelessWidget {
  const LudoRoyaleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Strings.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const HomeScreen(),
    );
  }
}
