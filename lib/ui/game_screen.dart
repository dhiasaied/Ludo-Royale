import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../game/board_layout.dart';
import '../game/constants.dart';
import '../game/engine.dart';
import '../render/dice_painter.dart';
import '../theme/app_theme.dart';
import '../render/scene.dart';
import '../render/scene_renderer.dart';
import '../state/app_state.dart';
import '../state/game_controller.dart';
import 'podium_screen.dart';
import 'strings.dart';
import 'widgets/common.dart';
import 'widgets/dialogs.dart';

class GameScreen extends StatefulWidget {
  final GameController controller;
  const GameScreen({super.key, required this.controller});

  /// Builds a screen (and its controller) for [engine].
  static Widget create(AppState app, LudoEngine engine) => GameScreen(
        controller: GameController(
          engine: engine,
          sound: app.sound,
          storage: app.storage,
          settings: app.settings,
        ),
      );

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  GameController get c => widget.controller;
  late final SceneRenderer _renderer = SceneRenderer(c.scene);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.scene.yaw = _chooseYaw();
    c.onSaveError = () {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(Strings.saveFailed)));
    };
    c.addListener(_onController);
    // The single ticker that drives every animation of the match.
    _ticker = createTicker((now) {
      final dt = (now - _last).inMicroseconds / 1e6;
      _last = now;
      c.tick(dt);
    })
      ..start();
    WidgetsBinding.instance.addPostFrameCallback((_) => c.start());
  }

  /// Rotates the view so the first human player's stable is bottom-left.
  double _chooseYaw() {
    final slots = c.engine.config.players;
    final me =
        slots.firstWhere((p) => !p.isAi, orElse: () => slots.first).color;
    for (var k = 0; k < 4; k++) {
      final yaw = k * math.pi / 2;
      final q = quadrant(me, yaw);
      if (q.$1 && !q.$2) return yaw; // left and bottom
    }
    return 0;
  }

  /// (isLeft, isTop) screen quadrant of a colour's stable for camera [yaw].
  static (bool, bool) quadrant(PlayerColor color, double yaw) {
    final s = stableCenter(color);
    final x = s.col - 7.0, z = s.row - 7.0;
    final right = x * math.cos(yaw) - z * math.sin(yaw);
    final toward = x * math.sin(yaw) + z * math.cos(yaw);
    return (right < 0, toward < 0);
  }

  void _onController() {
    if (!mounted) return;
    if (c.gameOver && !c.busy && !_leaving) {
      _leaving = true;
      final engine = c.engine;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => PodiumScreen(
              rankings: List.of(engine.rankings), config: engine.config)));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Backgrounded or interrupted by a call: pause (and save).
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      c.setPaused(true);
    }
    if (state == AppLifecycleState.resumed) {
      _last = Duration.zero;
      // Restart the clock cleanly so dt does not jump.
      _ticker.stop();
      _ticker.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.removeListener(_onController);
    _ticker.dispose();
    c.dispose();
    super.dispose();
  }

  Future<void> _exit() async {
    final was = c.paused;
    c.setPaused(true);
    final ok = await showExitDialog(context);
    if (!mounted) return;
    if (ok) {
      _leaving = true;
      Navigator.of(context).pop();
    } else if (!was) {
      c.setPaused(false);
    }
  }

  Future<void> _rules() async {
    final was = c.paused;
    c.setPaused(true);
    await showRulesDialog(context);
    if (mounted && !was) c.setPaused(false);
  }

  void _onTap(TapUpDetails d) {
    final ids = c.movableHorseIds.toList();
    if (ids.isEmpty) return;
    final id = _renderer.pick(d.localPosition, ids);
    if (id != null) c.tapHorse(id);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: c,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _exit();
        },
        child: Scaffold(
          body: LayoutBuilder(builder: (context, box) {
            c.scene.calm = calmOf(context);
            final pad = MediaQuery.paddingOf(context);
            final landscape = box.maxWidth > box.maxHeight;
            final cardW =
                math.min(168.0, box.maxWidth * (landscape ? 0.24 : 0.36));
            const bar = AppSize.touch + AppSpace.x2; // toolbar height + gap
            _renderer.insets = landscape
                ? EdgeInsets.fromLTRB(
                    pad.left + cardW + AppSpace.x2,
                    pad.top + bar,
                    pad.right + cardW + AppSpace.x2,
                    pad.bottom + AppSpace.x1)
                : EdgeInsets.fromLTRB(
                    pad.left + AppSpace.x1,
                    pad.top + bar + 84,
                    pad.right + AppSpace.x1,
                    pad.bottom + 96);
            return Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: _onTap,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _ScenePainter(_renderer, c.scene),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: pad.top + AppSpace.x1,
                  left: pad.left + AppSpace.x1,
                  right: pad.right + AppSpace.x1,
                  child: _Toolbar(onExit: _exit, onRules: _rules),
                ),
                // Player cards (with the die beside the active one).
                for (final slot in c.engine.config.players)
                  _placeCard(slot, pad, landscape, cardW),
                const _StatusLayer(),
                const _PauseLayer(),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _placeCard(
      PlayerSlot slot, EdgeInsets pad, bool landscape, double cardW) {
    final (left, top) = quadrant(slot.color, c.scene.yaw);
    const below = AppSpace.x1 + AppSize.touch + AppSpace.x2;
    final double? t = top ? pad.top + below : null;
    final double? b = top ? null : pad.bottom + AppSpace.x1;
    return Positioned(
      top: t,
      bottom: b,
      left: left ? pad.left + AppSpace.x1 : null,
      right: left ? null : pad.right + AppSpace.x1,
      child: _PlayerCard(slot: slot, onLeft: left, width: cardW),
    );
  }
}

class _ScenePainter extends CustomPainter {
  final SceneRenderer renderer;
  _ScenePainter(this.renderer, Scene scene) : super(repaint: scene);
  @override
  void paint(Canvas canvas, Size size) => renderer.paint(canvas, size);
  @override
  bool shouldRepaint(_ScenePainter oldDelegate) =>
      oldDelegate.renderer != renderer;
}

class _Toolbar extends StatelessWidget {
  final VoidCallback onExit;
  final VoidCallback onRules;
  const _Toolbar({required this.onExit, required this.onRules});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.read<GameController>();
    return Row(
      children: [
        RoundIconButton(
            icon: Icons.pause_rounded,
            tooltip: Strings.pause,
            onPressed: () => c.setPaused(true)),
        const SizedBox(width: AppSpace.x1),
        RoundIconButton(
            icon: app.settings.sound
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded,
            tooltip: Strings.sound,
            onPressed: () => app.update((s) => s.sound = !s.sound)),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CrownEmblem(size: 26),
              const SizedBox(width: AppSpace.x1),
              Flexible(
                child: Text(Strings.appName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.title),
              ),
            ],
          ),
        ),
        RoundIconButton(
            icon: Icons.menu_book_rounded,
            tooltip: Strings.rules,
            onPressed: onRules),
        const SizedBox(width: AppSpace.x1),
        RoundIconButton(
            icon: Icons.logout_rounded,
            tooltip: Strings.exit,
            onPressed: onExit),
      ],
    );
  }
}

class _PlayerCard extends StatelessWidget {
  final PlayerSlot slot;
  final bool onLeft;
  final double width;
  const _PlayerCard(
      {required this.slot, required this.onLeft, required this.width});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<GameController>();
    final e = c.engine;
    final active = e.currentColor == slot.color && !c.gameOver;
    final color = LudoPalette.of(slot.color);
    final rank = e.rankings.indexOf(slot.color);
    final name = Strings.playerName(slot);
    final role = slot.isAi
        ? Strings.level(slot.level)
        : (c.humanCount == 1 ? Strings.you : Strings.human);
    final home = e.homeCount(slot.color);
    final need = e.config.horsesToWin;
    final timer = active ? c.timeLeft : null;

    final card = AnimatedContainer(
      duration: AppMotion.normal,
      curve: AppMotion.curve,
      width: width,
      padding: const EdgeInsets.only(bottom: AppDepth.card),
      decoration: BoxDecoration(
        color: active ? LudoPalette.darkOf(slot.color) : AppColors.surfaceEdge,
        borderRadius: AppRadius.mdAll,
        boxShadow: AppShadows.subtle,
      ),
      child: AnimatedContainer(
        duration: AppMotion.normal,
        curve: AppMotion.curve,
        padding: const EdgeInsets.all(AppSpace.x1),
        decoration: BoxDecoration(
          color: active ? AppColors.surfaceRaised : AppColors.surface,
          borderRadius: AppRadius.mdAll,
          border: Border.all(
              color: active ? color : AppColors.border,
              width: active ? AppSize.borderActive : AppSize.border),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  HorseAvatar(color: slot.color, size: 36, robot: slot.isAi),
                  if (timer != null)
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                        value: timer / GameController.turnSeconds,
                        strokeWidth: 3,
                        color: timer < 5 ? AppColors.danger : color,
                        backgroundColor: AppColors.border,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.x1),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.labelSmall.copyWith(fontSize: 15)),
                  Text(
                      rank >= 0 ? '${Strings.placeName(rank + 1)} place' : role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption),
                  const SizedBox(height: AppSpace.half),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < need; i++)
                            AnimatedContainer(
                              duration: AppMotion.slow,
                              curve: Curves.easeOutBack,
                              width: i < home ? 9 : 8,
                              height: i < home ? 9 : 8,
                              margin: const EdgeInsetsDirectional.only(
                                  end: AppSpace.half),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i < home ? color : Colors.transparent,
                                border: Border.all(
                                    color: i < home
                                        ? color
                                        : AppColors.borderStrong,
                                    width: 1.5),
                              ),
                            ),
                          const SizedBox(width: AppSpace.half),
                          AnimatedCount(
                              value: home,
                              style: AppFonts.fredoka(12, 650,
                                  color: home > 0
                                      ? color
                                      : AppColors.textSecondary)),
                          Text('/$need', style: AppText.caption),
                        ],
                      )),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    // "YOUR TURN" tag sitting on the active card's top edge.
    final tagged = Stack(
      clipBehavior: Clip.none,
      children: [
        card,
        Positioned(
          top: -10,
          left: onLeft ? AppSpace.x1 : null,
          right: onLeft ? null : AppSpace.x1,
          child: AnimatedScale(
            scale: active ? 1 : 0,
            duration: AppMotion.normal,
            curve: active ? Curves.easeOutBack : Curves.easeIn,
            child: TagChip(
              text: slot.isAi || c.humanCount > 1
                  ? Strings.turnTag
                  : Strings.yourTurnTag,
              color: color,
              textColor: LudoPalette.ink,
            ),
          ),
        ),
      ],
    );

    final dice = _DiceButton(visible: active, color: slot.color);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!onLeft) dice,
          BounceOnTrigger(trigger: active, amount: 0.08, child: tagged),
          if (onLeft) dice,
        ],
      ),
    );
  }
}

/// The die beside the active player's card: a chunky button that hops
/// gently while it is waiting to be rolled.
class _DiceButton extends StatefulWidget {
  final bool visible;
  final PlayerColor color;
  const _DiceButton({required this.visible, required this.color});

  @override
  State<_DiceButton> createState() => _DiceButtonState();
}

class _DiceButtonState extends State<_DiceButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hop =
      AnimationController(vsync: this, duration: AppMotion.diceHop);

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<GameController>();
    final canRoll = c.canRoll && widget.visible;
    final hop = canRoll && !calmOf(context);
    if (hop && !_hop.isAnimating) {
      _hop.repeat();
    } else if (!hop && _hop.isAnimating) {
      _hop
        ..stop()
        ..value = 0;
    }
    return AnimatedOpacity(
      duration: AppMotion.fast,
      opacity: widget.visible ? 1 : 0,
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.x1),
          child: AnimatedBuilder(
            animation: _hop,
            builder: (context, child) {
              // A quick hop then a rest, like a die eager to be thrown.
              final t = _hop.value;
              final y = t < 0.35 ? -8 * math.sin(t / 0.35 * math.pi) : 0.0;
              return Transform.translate(offset: Offset(0, y), child: child);
            },
            child: SizedBox(
              width: 64,
              child: ChunkyButton(
                onPressed: canRoll ? () => c.rollDice() : null,
                feedback: false,
                variant: ChunkyVariant.secondary,
                faceColor: canRoll ? AppColors.accent : null,
                edgeColor: canRoll ? AppColors.accentEdge : null,
                height: 60,
                depth: AppDepth.button,
                padding: const EdgeInsets.all(AppSpace.x1),
                semanticLabel: Strings.tapDice,
                child: CustomPaint(
                    size: const Size.square(44), painter: DicePainter(c.scene)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusLayer extends StatelessWidget {
  const _StatusLayer();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<GameController>();
    String? hint;
    if (c.isHumanTurn && !c.busy && !c.paused && !c.gameOver) {
      hint = c.engine.phase == Phase.awaitingRoll
          ? Strings.tapDice
          : Strings.pickHorse;
    }
    final msg = c.message;
    Widget pop(Widget child, Animation<double> a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
              scale: Tween(begin: 0.6, end: 1.0).animate(
                  CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
              child: child),
        );
    return IgnorePointer(
      child: Stack(
        children: [
          Align(
            alignment: const Alignment(0, -0.25),
            child: AnimatedSwitcher(
              duration: AppMotion.slow,
              transitionBuilder: pop,
              child: msg == null
                  ? const SizedBox.shrink()
                  : _Pill(
                      text: msg,
                      key: ValueKey(msg),
                      big: true,
                      accent: LudoPalette.of(c.current)),
            ),
          ),
          Align(
            alignment: const Alignment(0, 0.62),
            child: AnimatedSwitcher(
              duration: AppMotion.normal,
              transitionBuilder: pop,
              child: hint == null || msg != null
                  ? const SizedBox.shrink()
                  : _Pill(
                      text: hint,
                      key: ValueKey(hint),
                      accent: LudoPalette.of(c.current)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Status pill: chunky flat slab with a player-colour marker.
class _Pill extends StatelessWidget {
  final String text;
  final bool big;
  final Color? accent;
  const _Pill({super.key, required this.text, this.big = false, this.accent});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: ChunkyBox(
        depth: AppDepth.chip,
        radius: BorderRadius.circular(AppRadius.pill),
        border: accent ?? AppColors.borderStrong,
        face: big ? AppColors.surfaceRaised : AppColors.surface,
        padding: EdgeInsets.symmetric(
            horizontal: AppSpace.x2,
            vertical: big ? AppSpace.x1 + AppSpace.half : AppSpace.x1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (accent != null) ...[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: AppColors.surfaceEdge, width: 1.5)),
              ),
              const SizedBox(width: AppSpace.x1),
            ],
            Flexible(
              child: Text(text,
                  textAlign: TextAlign.center,
                  style: big ? AppText.title : AppText.labelSmall),
            ),
          ],
        ),
      ),
    );
  }
}

class _PauseLayer extends StatelessWidget {
  const _PauseLayer();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<GameController>();
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !c.paused,
        child: AnimatedOpacity(
          duration: AppMotion.normal,
          opacity: c.paused ? 1 : 0,
          child: Container(
            color: AppColors.scrim,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(AppSpace.x3),
            child: AnimatedScale(
              duration: AppMotion.slow,
              curve: Curves.easeOutBack,
              scale: c.paused ? 1 : 0.9,
              child: SizedBox(
                width: 320,
                child: ChunkyBox(
                  radius: AppRadius.xlAll,
                  padding: const EdgeInsets.all(AppSpace.x3),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: CrownEmblem(size: 56)),
                      const SizedBox(height: AppSpace.x2),
                      Text(Strings.paused,
                          textAlign: TextAlign.center, style: AppText.headline),
                      const SizedBox(height: AppSpace.x3),
                      RoyalButton(
                        label: Strings.continueGame,
                        icon: Icons.play_arrow_rounded,
                        pulse: c.paused,
                        onPressed: c.paused ? () => c.setPaused(false) : null,
                      ),
                      const SizedBox(height: AppSpace.x2),
                      RoyalButton(
                        label: Strings.settings,
                        icon: Icons.settings_rounded,
                        secondary: true,
                        compact: true,
                        onPressed:
                            c.paused ? () => showSettingsDialog(context) : null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
