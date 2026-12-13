import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import '../game/constants.dart';
import '../game/engine.dart';
import '../theme/app_theme.dart';
import '../render/showcase_painter.dart';
import '../state/app_state.dart';
import 'game_screen.dart';
import 'strings.dart';
import 'widgets/common.dart';

/// End screen: podium with the winners' horses, confetti and two buttons.
class PodiumScreen extends StatefulWidget {
  final List<PlayerColor> rankings;
  final GameConfig config;
  const PodiumScreen({super.key, required this.rankings, required this.config});

  @override
  State<PodiumScreen> createState() => _PodiumScreenState();
}

class _PodiumScreenState extends State<PodiumScreen>
    with TickerProviderStateMixin {
  late final AnimationController _confetti =
      AnimationController(vsync: this, duration: const Duration(seconds: 20))
        ..repeat();
  late final Ticker _ticker;
  final ValueNotifier<double> _clock = ValueNotifier(0);
  late final List<ShowcaseHorse> _horses;
  late final List<PodiumBlock> _blocks;

  // Podium slots: x position and height for 1st, 2nd, 3rd.
  static const _slotX = [0.0, -1.25, 1.25];
  static const _slotH = [0.9, 0.6, 0.4];

  @override
  void initState() {
    super.initState();
    final n = math.min(3, widget.rankings.length);
    _horses = [for (var i = 0; i < n; i++) ShowcaseHorse(widget.rankings[i])];
    _blocks = [
      for (var i = 0; i < n; i++)
        PodiumBlock(_slotX[i], _slotH[i], 1.1, LudoPalette.podium[i]),
    ];
    _ticker = createTicker(_tick)..start();
  }

  /// Seconds since the screen opened (drives the podium rise).
  double _since = 0;
  bool _calm = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _calm = calmOf(context, listen: false);
  }

  /// Rise progress of podium place [i]: 3rd, then 2nd, then 1st.
  double _rise(int i) {
    if (_calm) return 1;
    final total = AppMotion.podiumRise.inMicroseconds / 1e6;
    final start = const [0.4, 0.2, 0.0][i] * total;
    final v = ((_since - start) / (total * 0.45)).clamp(0.0, 1.0);
    return Curves.easeOutBack.transform(v);
  }

  void _tick(Duration d) {
    final t = d.inMicroseconds / 1e6;
    _since = t;
    for (var i = 0; i < _blocks.length; i++) {
      _blocks[i].rise = _rise(i);
    }
    for (var i = 0; i < _horses.length; i++) {
      final p = _horses[i].pose;
      final rise = _rise(i);
      // Each horse pops onto its block once the block has risen.
      final appear = _calm
          ? 1.0
          : const ElasticOutCurve(0.5)
              .transform(((rise - 0.85) / 0.15).clamp(0.0, 1.0));
      final jump = i == 0
          ? (math.sin(t * 5)).abs() * 0.35
          : (math.sin(t * 4 + i)).abs() * 0.15;
      p
        ..x = _slotX[i]
        ..z = 0
        ..y = _slotH[i] * rise.clamp(0.0, 1.2)
        ..hop = jump
        ..yaw = i == 0 ? t * 1.4 : math.sin(t + i) * 0.5
        ..legSwing = math.sin(t * 10 + i) * 0.3
        ..tailSwing = math.sin(t * 6 + i) * 0.5
        ..breath = math.sin(t * 2 + i)
        ..headLift = 1
        ..rear = i == 0 ? (0.5 + 0.5 * math.sin(t * 2.5)) * 0.6 : 0
        ..scale = 0.85 * appear;
    }
    _clock.value = t;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _confetti.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
                child: CustomPaint(
                    painter:
                        ConfettiPainter(_confetti, calm: calmOf(context)))),
          ),
          SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final landscape = box.maxWidth > box.maxHeight;
              // Pull the camera back on narrow stages so all three blocks
              // and horses stay in frame.
              final stage = LayoutBuilder(builder: (context, sb) {
                final aspect = sb.maxHeight > 0 && sb.maxWidth.isFinite
                    ? sb.maxWidth / sb.maxHeight
                    : 1.5;
                final d = math.max(6.4, 7.4 / aspect);
                return CustomPaint(
                  size: Size.infinite,
                  painter: ShowcasePainter(
                    horses: _horses,
                    blocks: _blocks,
                    clock: _clock,
                    eye: vm.Vector3(0, 2.6 * d / 6.4, d),
                    target: vm.Vector3(0, 0.8, 0),
                  ),
                );
              });
              final names = Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final i in [1, 0, 2])
                    if (i < _horses.length)
                      Expanded(
                        child: Column(
                          children: [
                            Text(Strings.placeName(i + 1),
                                style: i == 0 ? AppText.title : AppText.label),
                            const SizedBox(height: AppSpace.half),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                      color: LudoPalette.of(widget.rankings[i]),
                                      shape: BoxShape.circle),
                                ),
                                const SizedBox(width: AppSpace.x1),
                                Text(
                                    Strings.playerName(widget.config
                                        .slotOf(widget.rankings[i])),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.caption),
                              ],
                            ),
                          ],
                        ),
                      )
                    else
                      const Expanded(child: SizedBox()),
                ],
              );
              final buttons = Row(
                children: [
                  Expanded(
                    child: RoyalButton(
                      label: Strings.playAgain,
                      icon: Icons.replay_rounded,
                      pulse: true,
                      onPressed: () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                              builder: (_) => GameScreen.create(
                                  app, LudoEngine(widget.config)))),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(
                    child: RoyalButton(
                      label: Strings.menu,
                      icon: Icons.home_rounded,
                      secondary: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              );
              return Padding(
                padding: EdgeInsets.all(landscape ? AppSpace.x2 : AppSpace.x3),
                child: Column(
                  children: [
                    _Congrats(
                        winner: widget.rankings.first,
                        name: Strings.playerName(
                            widget.config.slotOf(widget.rankings.first)),
                        compact: landscape),
                    Expanded(child: stage),
                    // Names follow the podium order left to right.
                    Directionality(
                        textDirection: TextDirection.ltr, child: names),
                    SizedBox(height: landscape ? AppSpace.x1 : AppSpace.x2),
                    Entrance(
                      index: 2,
                      delay: AppMotion.podiumRise,
                      child: Text(Strings.rematch,
                          style: AppFonts.fredoka(15, 500,
                              color: AppColors.textSecondary)),
                    ),
                    const SizedBox(height: AppSpace.x1),
                    Entrance(
                      index: 3,
                      delay: AppMotion.podiumRise,
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: buttons),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Pop-in congratulations: crown, "Congratulations, Red!" (winner colour) and a
/// subtitle, scaling in with a springy overshoot.
class _Congrats extends StatelessWidget {
  final PlayerColor winner;
  final String name;
  final bool compact;
  const _Congrats(
      {required this.winner, required this.name, required this.compact});

  @override
  Widget build(BuildContext context) {
    final calm = calmOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: calm ? 1 : 0, end: 1),
      duration: AppMotion.release * 2,
      curve: const ElasticOutCurve(0.7),
      builder: (context, v, child) => Transform.scale(
          scale: 0.5 + 0.5 * v,
          child: Opacity(opacity: v.clamp(0.0, 1.0), child: child)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!compact) ...[
            const CrownEmblem(size: 56),
            const SizedBox(height: AppSpace.x1),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(Strings.congrats(name),
                textAlign: TextAlign.center,
                style: (compact ? AppText.headline : AppText.display).copyWith(
                  shadows: const [
                    Shadow(
                        color: AppColors.surfaceEdge,
                        offset: Offset(0, 3),
                        blurRadius: 0)
                  ],
                )),
          ),
          const SizedBox(height: AppSpace.half),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                    color: LudoPalette.of(winner), shape: BoxShape.circle),
              ),
              const SizedBox(width: AppSpace.x1),
              Flexible(
                child: Text(Strings.champion,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.fredoka(15, 600, color: AppColors.accent)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
