import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import '../game/constants.dart';
import '../render/showcase_painter.dart';
import '../theme/app_theme.dart';
import '../state/app_state.dart';
import 'game_screen.dart';
import 'setup_screen.dart';
import 'strings.dart';
import 'widgets/common.dart';
import 'widgets/dialogs.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  /// The animated splash plays once per app launch.
  static bool _splashPlayed = false;

  late final Ticker _ticker;
  AnimationController? _splash;
  Duration _entranceDelay = Duration.zero;
  final ValueNotifier<double> _clock = ValueNotifier(0);
  final List<ShowcaseHorse> _horses = [
    for (final c in PlayerColor.values) ShowcaseHorse(c),
  ];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_splashPlayed) {
      _splashPlayed = true;
      if (!calmOf(context, listen: false)) {
        _splash = AnimationController(vsync: this, duration: AppMotion.splash)
          ..addStatusListener((s) {
            if (s == AnimationStatus.completed && mounted) {
              setState(() {
                _splash?.dispose();
                _splash = null;
              });
            }
          })
          ..forward();
        _entranceDelay = AppMotion.splash * 0.8;
      }
    }
  }

  void _tick(Duration d) {
    final t = d.inMicroseconds / 1e6;
    // Four horses galloping round a little carousel.
    for (var i = 0; i < _horses.length; i++) {
      final a = t * 0.6 + i * math.pi / 2;
      final p = _horses[i].pose;
      p
        ..x = math.cos(a) * 1.5
        ..z = math.sin(a) * 0.9
        ..yaw = math.atan2(-math.sin(a) * 1.5, math.cos(a) * 0.9)
        ..hop = (math.sin(t * 9 + i)).abs() * 0.18
        ..legSwing = math.sin(t * 18 + i) * 0.6
        ..tailSwing = math.sin(t * 5 + i) * 0.4
        ..breath = math.sin(t * 2 + i)
        ..headLift = 0.5 + 0.5 * math.sin(t * 1.5 + i)
        ..scale = 0.95;
    }
    _clock.value = t;
  }

  @override
  void dispose() {
    _splash?.dispose();
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(() {}); // refresh "resume" availability
  }

  void _resume() {
    final app = context.read<AppState>();
    final r = app.storage.loadGame();
    if (r.engine == null) {
      if (r.corrupted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text(Strings.loadFailed)));
      }
      setState(() {});
      return;
    }
    _open(GameScreen.create(app, r.engine!));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final hasSave = app.hasSavedGame;
    final calm = calmOf(context);
    final splash = _splash;
    return Scaffold(
      body: Stack(
        children: [
          // Living background: flat pawns, stars and dice drifting slowly.
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                    painter: FloatingDecorPainter(_clock, calm: calm)),
              ),
            ),
          ),
          SafeArea(child: LayoutBuilder(builder: (context, c) {
            final landscape = c.maxWidth > c.maxHeight;
            final logoScale = landscape
                ? math.min(1.0, c.maxHeight / 360)
                : math.min(1.0, c.maxWidth / 340);
            final showcase = SizedBox(
              height: landscape ? c.maxHeight * 0.48 : c.maxHeight * 0.3,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: ShowcasePainter(
                    horses: _horses,
                    clock: _clock,
                    eye: vm.Vector3(0, 2.6, 6.2),
                    target: vm.Vector3(0, 0.4, 0),
                  ),
                  size: Size.infinite,
                ),
              ),
            );
            final title = Entrance(
              delay: _entranceDelay,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: _clock,
                    builder: (context, t, _) => RoyalLogo(
                        scale: logoScale,
                        sway: calm ? 0 : math.sin(t * 1.6) * 0.06),
                  ),
                  const SizedBox(height: AppSpace.x1),
                  Text(Strings.tagline,
                      textAlign: TextAlign.center,
                      style: AppFonts.fredoka(16, 500,
                          color: AppColors.textSecondary, letterSpacing: 1)),
                ],
              ),
            );
            var i = 0;
            Widget step(Widget w) =>
                Entrance(index: ++i, delay: _entranceDelay, child: w);
            final buttons = ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hasSave) ...[
                    step(RoyalButton(
                        label: Strings.resume,
                        icon: Icons.play_arrow_rounded,
                        pulse: true,
                        onPressed: _resume)),
                    const SizedBox(height: AppSpace.x2),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: step(ModeCard(
                          label: Strings.vsComputer,
                          hint: Strings.vsComputerHint,
                          left: const HorseAvatar(
                              color: PlayerColor.red, size: 44),
                          right: const HorseAvatar(
                              color: PlayerColor.blue, size: 44, robot: true),
                          primary: !hasSave,
                          onPressed: () =>
                              _open(const SetupScreen(vsComputer: true)),
                        )),
                      ),
                      const SizedBox(width: AppSpace.x2),
                      Expanded(
                        child: step(ModeCard(
                          label: Strings.local,
                          hint: Strings.localHint,
                          left: const HorseAvatar(
                              color: PlayerColor.green, size: 44),
                          right: const HorseAvatar(
                              color: PlayerColor.yellow, size: 44),
                          onPressed: () =>
                              _open(const SetupScreen(vsComputer: false)),
                        )),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.x2),
                  step(Row(
                    children: [
                      Expanded(
                        child: RoyalButton(
                            label: Strings.settings,
                            icon: Icons.settings_rounded,
                            secondary: true,
                            compact: true,
                            onPressed: () => showSettingsDialog(context)),
                      ),
                      const SizedBox(width: AppSpace.x2),
                      Expanded(
                        child: RoyalButton(
                            label: Strings.rules,
                            icon: Icons.menu_book_rounded,
                            secondary: true,
                            compact: true,
                            onPressed: () => showRulesDialog(context)),
                      ),
                    ],
                  )),
                ],
              ),
            );
            if (landscape) {
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [title, showcase],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppSpace.x3),
                          child: buttons),
                    ),
                  ),
                ],
              );
            }
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.x3, vertical: AppSpace.x3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(height: AppSpace.x2),
                      title,
                      showcase,
                      buttons,
                    ],
                  ),
                ),
              ),
            );
          })),
          if (splash != null) Positioned.fill(child: _Splash(splash)),
        ],
      ),
    );
  }
}

/// Animated launch screen: the crown pops in, the two words slide in, four
/// player-coloured dots hop while loading, then everything fades away.
class _Splash extends StatelessWidget {
  final Animation<double> t;
  const _Splash(this.t);

  static double _seg(double v, double a, double b) =>
      ((v - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: t,
      builder: (context, _) {
        final v = t.value;
        final crown = const ElasticOutCurve(0.6).transform(_seg(v, 0, 0.4));
        final w1 = Curves.easeOutBack.transform(_seg(v, 0.15, 0.4));
        final w2 = Curves.easeOutBack.transform(_seg(v, 0.25, 0.5));
        final dots = _seg(v, 0.3, 0.85);
        final fade = 1 - Curves.easeIn.transform(_seg(v, 0.82, 1));
        final word = AppText.logo.copyWith(
          fontSize: 52,
          shadows: const [
            Shadow(
                color: AppColors.surfaceEdge,
                offset: Offset(0, 5),
                blurRadius: 0)
          ],
        );
        return IgnorePointer(
          ignoring: v > 0.85,
          child: Opacity(
            opacity: fade,
            child: ColoredBox(
              color: AppColors.background,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.scale(
                        scale: crown, child: const CrownEmblem(size: 112)),
                    const SizedBox(height: AppSpace.x2),
                    Opacity(
                      opacity: w1.clamp(0.0, 1.0),
                      child: Transform.translate(
                          offset: Offset(-60 * (1 - w1), 0),
                          child: Text('LUDO', style: word)),
                    ),
                    Opacity(
                      opacity: w2.clamp(0.0, 1.0),
                      child: Transform.translate(
                          offset: Offset(60 * (1 - w2), 0),
                          child: Text('ROYALE',
                              style: word.copyWith(color: AppColors.accent))),
                    ),
                    const SizedBox(height: AppSpace.x4),
                    Opacity(
                      opacity: (dots * 4).clamp(0.0, 1.0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < 4; i++)
                            Transform.translate(
                              offset: Offset(
                                  0,
                                  -10 *
                                      math.max(
                                          0,
                                          math.sin(
                                              dots * math.pi * 4 - i * 0.7))),
                              child: Container(
                                width: 14,
                                height: 14,
                                margin: const EdgeInsets.symmetric(
                                    horizontal: AppSpace.half),
                                decoration: BoxDecoration(
                                  color: LudoPalette.player[i],
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: AppColors.surfaceEdge, width: 2),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.x2),
                    Opacity(
                      opacity: (dots * 4).clamp(0.0, 1.0),
                      child: Text(Strings.loading, style: AppText.bodyMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
