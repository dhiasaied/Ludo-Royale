// Animated building blocks of the Ludo Royale look: chunky flat buttons and
// cards (a darker bottom edge instead of any gradient), staggered entrances,
// bounces, an animated counter, the flat logo and the floating menu decor.
// Every duration and curve comes from AppMotion in the theme file.

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

// ------------------------------------------------------------ helpers

/// True when animations should be calm: the in-app "Reduce animations"
/// setting or the platform's own accessibility switch.
bool calmOf(BuildContext context, {bool listen = true}) {
  final app = Provider.of<AppState?>(context, listen: listen);
  final platform = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return platform || (app?.reduceMotion ?? false);
}

/// Plays the soft click (and light haptic) for a button press.
void uiFeedback(BuildContext context, {bool primary = false}) {
  Provider.of<AppState?>(context, listen: false)?.uiFeedback(primary: primary);
}

/// Five-point star path centred on [c] (shared by the logo, confetti and the
/// board effects).
Path starPath(Offset c, double r, {double inner = 0.48, Path? into}) {
  final p = (into ?? Path())..reset();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final rr = i.isEven ? r : r * inner;
    final o = Offset(c.dx + math.cos(a) * rr, c.dy + math.sin(a) * rr);
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

// ------------------------------------------------------------ chunky box

/// A flat "chunky" slab: a solid face sitting on a darker edge of [depth].
class ChunkyBox extends StatelessWidget {
  final Widget child;
  final Color face;
  final Color edge;
  final Color? border;
  final double depth;
  final BorderRadius? radius;
  final EdgeInsetsGeometry padding;

  const ChunkyBox({
    super.key,
    required this.child,
    this.face = AppColors.surface,
    this.edge = AppColors.surfaceEdge,
    this.border = AppColors.border,
    this.depth = AppDepth.card,
    this.radius,
    this.padding = const EdgeInsets.all(AppSpace.x2),
  });

  @override
  Widget build(BuildContext context) {
    final r = radius ?? AppRadius.lgAll;
    return Container(
      padding: EdgeInsets.only(bottom: depth),
      decoration: BoxDecoration(
          color: edge, borderRadius: r, boxShadow: AppShadows.subtle),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: face,
          borderRadius: r,
          border: border == null
              ? null
              : Border.all(color: border!, width: AppSize.border),
        ),
        child: child,
      ),
    );
  }
}

// ------------------------------------------------------------ buttons

enum ChunkyVariant { primary, secondary, danger }

/// Chunky flat button with the full interaction set:
/// press = scale 0.95 + face sinks onto its edge (shadow pulls in),
/// release = small elastic bounce, light haptic + soft click,
/// hover (web/desktop) = slight lift, optional gentle pulse.
class ChunkyButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final ChunkyVariant variant;
  final double height;
  final double depth;
  final bool pulse;
  final bool primarySound;
  final EdgeInsetsGeometry padding;
  final BorderRadius? radius;
  final String? semanticLabel;
  final Color? faceColor;
  final Color? edgeColor;

  /// Plays the click sound and haptic on press (off where the action has
  /// its own sound, like the die).
  final bool feedback;

  const ChunkyButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.variant = ChunkyVariant.primary,
    this.height = AppSize.button,
    this.depth = AppDepth.button,
    this.pulse = false,
    this.primarySound = false,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpace.x3),
    this.radius,
    this.semanticLabel,
    this.faceColor,
    this.edgeColor,
    this.feedback = true,
  });

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton>
    with TickerProviderStateMixin {
  // Unbounded so the elastic release can overshoot (a tiny bounce).
  late final AnimationController _press =
      AnimationController.unbounded(vsync: this, value: 0);
  late final AnimationController _hover =
      AnimationController(vsync: this, duration: AppMotion.hover);
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: AppMotion.pulse);
  bool _down = false;

  bool get _enabled => widget.onPressed != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(ChunkyButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  void _syncPulse() {
    final on = widget.pulse && _enabled && !calmOf(context);
    if (on && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!on && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _press.dispose();
    _hover.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _onDown() {
    if (!_enabled) return;
    _down = true;
    _press.animateTo(1, duration: AppMotion.press, curve: AppMotion.pressCurve);
    if (widget.feedback) uiFeedback(context, primary: widget.primarySound);
  }

  void _onUp({bool fire = false}) {
    if (!_down) return;
    _down = false;
    if (calmOf(context, listen: false)) {
      _press.value = 0;
    } else {
      _press.animateTo(0,
          duration: AppMotion.release, curve: AppMotion.releaseCurve);
    }
    if (fire) widget.onPressed?.call();
  }

  void _activate() {
    // Keyboard / accessibility activation: a quick press-and-release.
    if (!_enabled) return;
    if (widget.feedback) uiFeedback(context, primary: widget.primarySound);
    _press.value = 1;
    _press.animateTo(0,
        duration: AppMotion.release, curve: AppMotion.releaseCurve);
    widget.onPressed?.call();
  }

  ({Color face, Color edge, Color fg, Color? border}) _colors() {
    if (!_enabled) {
      return (
        face: AppColors.surfaceRaised,
        edge: AppColors.surfaceEdge,
        fg: AppColors.textDisabled,
        border: AppColors.border,
      );
    }
    final c = switch (widget.variant) {
      ChunkyVariant.primary => (
          face: AppColors.accent,
          edge: AppColors.accentEdge,
          fg: AppColors.onAccent,
          border: null,
        ),
      ChunkyVariant.danger => (
          face: AppColors.danger,
          edge: AppColors.dangerEdge,
          fg: AppColors.onDanger,
          border: null,
        ),
      ChunkyVariant.secondary => (
          face: AppColors.surfaceRaised,
          edge: AppColors.surfaceEdge,
          fg: AppColors.textPrimary,
          border: AppColors.borderStrong,
        ),
    };
    return (
      face: widget.faceColor ?? c.face,
      edge: widget.edgeColor ?? c.edge,
      fg: c.fg,
      border: c.border,
    );
  }

  @override
  Widget build(BuildContext context) {
    final col = _colors();
    final r = widget.radius ?? AppRadius.mdAll;
    final depth = _enabled ? widget.depth : 2.0;
    final content = DefaultTextStyle.merge(
      style: AppText.label.copyWith(color: col.fg),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      child: IconTheme.merge(
        data: IconThemeData(color: col.fg, size: 22),
        child: widget.child,
      ),
    );

    final body = AnimatedBuilder(
      animation: Listenable.merge([_press, _hover, _pulse]),
      builder: (context, _) {
        final p = _press.value; // may overshoot below 0 on release
        final pc = p.clamp(0.0, 1.0);
        final h = _hover.value;
        final pulse = Curves.easeInOut.transform(_pulse.value);
        final scale = (1 - (1 - AppMotion.pressScale) * p) *
            (1 + (AppMotion.pulseScale - 1) * pulse);
        final sink = depth * pc - AppMotion.hoverLift * h * (1 - pc);
        final face = h > 0 && _enabled
            ? Color.lerp(col.face, Colors.white, 0.08 * h)!
            : col.face;
        return Transform.scale(
          scale: scale,
          child: SizedBox(
            height: widget.height + depth,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // The darker edge slab (stays put).
                Positioned(
                  left: 0,
                  right: 0,
                  top: depth,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: col.edge,
                      borderRadius: r,
                      boxShadow: _enabled ? AppShadows.chunky(pc) : null,
                    ),
                  ),
                ),
                // The face: sinks onto the edge when pressed.
                Positioned(
                  left: 0,
                  right: 0,
                  top: sink,
                  height: widget.height,
                  child: Container(
                    padding: widget.padding,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: face,
                      borderRadius: r,
                      border: col.border == null
                          ? null
                          : Border.all(
                              color: col.border!, width: AppSize.border),
                    ),
                    child: content,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: _enabled,
        mouseCursor:
            _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowHoverHighlight: (v) {
          if (calmOf(context, listen: false)) return;
          v ? _hover.forward() : _hover.reverse();
        },
        actions: {
          ActivateIntent:
              CallbackAction<ActivateIntent>(onInvoke: (_) => _activate()),
        },
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _onDown(),
          onTapUp: (_) => _onUp(fire: true),
          onTapCancel: () => _onUp(),
          child: body,
        ),
      ),
    );
  }
}

/// Square chunky icon button (48 dp touch target) for toolbars.
class ChunkyIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  const ChunkyIconButton(
      {super.key,
      required this.icon,
      required this.tooltip,
      required this.onPressed});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: SizedBox(
          width: AppSize.touch,
          child: ChunkyButton(
            onPressed: onPressed,
            variant: ChunkyVariant.secondary,
            height: AppSize.touch - AppDepth.icon,
            depth: AppDepth.icon,
            padding: EdgeInsets.zero,
            semanticLabel: tooltip,
            child: Icon(icon),
          ),
        ),
      );
}

// ------------------------------------------------------------ motion helpers

/// Fades and slides [child] in, [index] steps after [delay] (staggered lists).
class Entrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration delay;
  const Entrance(
      {super.key,
      required this.child,
      this.index = 0,
      this.delay = Duration.zero});

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _a;

  @override
  void initState() {
    super.initState();
    final lead = widget.delay + AppMotion.stagger * widget.index;
    final total = lead + AppMotion.entrance;
    _c = AnimationController(vsync: this, duration: total);
    final start = lead.inMicroseconds / total.inMicroseconds;
    _a = CurvedAnimation(
        parent: _c, curve: Interval(start, 1, curve: AppMotion.curve));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      if (calmOf(context, listen: false)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (context, child) => Opacity(
          opacity: _a.value,
          child: FractionalTranslation(
            translation: Offset(0, AppMotion.entranceSlide * (1 - _a.value)),
            child: child,
          ),
        ),
        child: widget.child,
      );
}

/// Plays a springy scale bounce whenever [trigger] turns true.
class BounceOnTrigger extends StatefulWidget {
  final bool trigger;
  final Widget child;
  final double amount;
  const BounceOnTrigger(
      {super.key,
      required this.trigger,
      required this.child,
      this.amount = 0.1});

  @override
  State<BounceOnTrigger> createState() => _BounceOnTriggerState();
}

class _BounceOnTriggerState extends State<BounceOnTrigger>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: AppMotion.bounce, value: 1);

  @override
  void didUpdateWidget(BounceOnTrigger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger &&
        !oldWidget.trigger &&
        !calmOf(context, listen: false)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = _c.value;
          // Quick swell, then a damped wobble back to rest.
          final s = 1 +
              widget.amount * math.sin(t * math.pi * 2.5) * math.exp(-t * 3.5);
          return Transform.scale(scale: s, child: child);
        },
        child: widget.child,
      );
}

/// A number that pops (scale + slide) whenever it changes.
class AnimatedCount extends StatelessWidget {
  final int value;
  final TextStyle style;
  const AnimatedCount({super.key, required this.value, required this.style});

  @override
  Widget build(BuildContext context) {
    final calm = calmOf(context);
    return AnimatedSwitcher(
      duration: calm ? Duration.zero : AppMotion.slow,
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
          scale: Tween(begin: 0.4, end: 1.0).animate(a),
          child: child,
        ),
      ),
      child: Text('$value', key: ValueKey(value), style: style),
    );
  }
}

// ------------------------------------------------------------ logo

/// Flat Ludo Royale emblem: a chunky golden crown studded with the four
/// player colours, resting on a navy band. [sway] tilts it gently.
class CrownEmblem extends StatelessWidget {
  final double size;
  final double sway;
  const CrownEmblem({super.key, this.size = 72, this.sway = 0});

  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: sway,
        child: CustomPaint(
            size: Size(size, size * 0.78), painter: const _CrownPainter()),
      );
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final depth = h * 0.08;
    Path crown(double dy) => Path()
      ..moveTo(w * 0.08, h * 0.86 + dy)
      ..lineTo(w * 0.02, h * 0.26 + dy)
      ..lineTo(w * 0.30, h * 0.52 + dy)
      ..lineTo(w * 0.50, h * 0.08 + dy)
      ..lineTo(w * 0.70, h * 0.52 + dy)
      ..lineTo(w * 0.98, h * 0.26 + dy)
      ..lineTo(w * 0.92, h * 0.86 + dy)
      ..close();
    // Edge (darker gold) then face.
    canvas.drawPath(crown(depth), Paint()..color = AppColors.accentEdge);
    canvas.drawPath(crown(0), Paint()..color = AppColors.accent);
    // Tip balls.
    final tip = Paint()..color = AppColors.accent;
    final tipEdge = Paint()..color = AppColors.accentEdge;
    for (final p in [
      Offset(w * 0.02, h * 0.24),
      Offset(w * 0.50, h * 0.06),
      Offset(w * 0.98, h * 0.24),
    ]) {
      canvas.drawCircle(p + Offset(0, depth * 0.6), w * 0.065, tipEdge);
      canvas.drawCircle(p, w * 0.065, tip);
    }
    // Band.
    final band = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.08, h * 0.66, w * 0.84, h * 0.2),
        Radius.circular(h * 0.06));
    canvas.drawRRect(band, Paint()..color = AppColors.accentEdge);
    // Jewels: one per player colour.
    for (var i = 0; i < 4; i++) {
      final c = Offset(w * (0.2 + i * 0.2), h * 0.76);
      canvas.drawCircle(c, w * 0.05, Paint()..color = LudoPalette.player[i]);
      canvas.drawCircle(c + Offset(-w * 0.015, -w * 0.015), w * 0.016,
          Paint()..color = const Color(0x99FFFFFF));
    }
  }

  @override
  bool shouldRepaint(_CrownPainter oldDelegate) => false;
}

/// Wordmark: crown above "Ludo Royale" in Fredoka with a solid offset edge.
class RoyalLogo extends StatelessWidget {
  final double scale;
  final double sway;
  const RoyalLogo({super.key, this.scale = 1, this.sway = 0});

  @override
  Widget build(BuildContext context) {
    final style = AppText.logo.copyWith(
      fontSize: AppText.logo.fontSize! * scale,
      shadows: [
        // A crisp, unblurred offset copy: a flat "edge", not a gradient.
        Shadow(
            color: AppColors.surfaceEdge,
            offset: Offset(0, 4 * scale),
            blurRadius: 0),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CrownEmblem(size: 64 * scale, sway: sway),
        SizedBox(height: AppSpace.x1 * scale),
        Text('Ludo Royale',
            textAlign: TextAlign.center,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: style),
      ],
    );
  }
}

// ------------------------------------------------------------ menu decor

/// Flat pawns, stars and dice floating and swaying behind the menu.
class FloatingDecorPainter extends CustomPainter {
  final ValueListenable<double> clock;
  final bool calm;
  FloatingDecorPainter(this.clock, {this.calm = false}) : super(repaint: clock);

  static final List<_Decor> _items = List.generate(16, (i) => _Decor(i));
  static final Path _path = Path();
  final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final t = calm ? 0.0 : clock.value;
    for (final d in _items) {
      final x = (d.x + math.sin(t * d.speed + d.phase) * 0.015) * size.width;
      final y = ((d.y - t * d.drift) % 1.15 - 0.075) * size.height;
      final r = d.size * math.min(size.width, size.height) * 0.06;
      final a = math.sin(t * d.speed * 0.8 + d.phase) * 0.35;
      _paint.color = d.color.withValues(alpha: AppColors.decorAlpha);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(a);
      switch (d.kind) {
        case 0: // pawn
          canvas.drawCircle(Offset(0, -r * 0.55), r * 0.38, _paint);
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(
                      center: Offset(0, r * 0.25),
                      width: r * 0.9,
                      height: r * 0.9),
                  Radius.circular(r * 0.3)),
              _paint);
          break;
        case 1: // star
          canvas.drawPath(starPath(Offset.zero, r * 0.7, into: _path), _paint);
          break;
        default: // die with pips cut out
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(
                      center: Offset.zero, width: r * 1.1, height: r * 1.1),
                  Radius.circular(r * 0.25)),
              _paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(FloatingDecorPainter oldDelegate) =>
      oldDelegate.calm != calm;
}

class _Decor {
  final double x, y, size, speed, phase, drift;
  final int kind;
  final Color color;
  _Decor(int i)
      : x = math.Random(i * 7 + 1).nextDouble(),
        y = math.Random(i * 13 + 5).nextDouble(),
        size = 0.6 + math.Random(i * 3 + 2).nextDouble() * 0.8,
        speed = 0.5 + math.Random(i * 5 + 3).nextDouble() * 0.7,
        phase = math.Random(i * 11 + 4).nextDouble() * 6.28,
        drift = 0.01 + math.Random(i * 17 + 6).nextDouble() * 0.015,
        kind = i % 3,
        color = i % 5 == 4 ? AppColors.accent : LudoPalette.player[i % 4];
}

/// Small rounded tag, e.g. "YOUR TURN" on the active player card.
class TagChip extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;
  const TagChip(
      {super.key,
      required this.text,
      required this.color,
      this.textColor = AppColors.onAccent});

  @override
  Widget build(BuildContext context) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpace.x1, vertical: 2),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.surfaceEdge, width: 1.5),
        ),
        child: Text(text,
            style: AppFonts.fredoka(11, 650,
                color: textColor, letterSpacing: 0.6)),
      );
}
