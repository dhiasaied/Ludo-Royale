import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/constants.dart';
import '../../theme/app_theme.dart';
import 'fx.dart';

export 'fx.dart';

/// The app's standard button: a chunky flat button (see ChunkyButton) with an
/// optional leading icon. Primary = gold accent; secondary = raised surface.
class RoyalButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool danger;
  final bool compact;
  final bool pulse;

  const RoyalButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.secondary = false,
    this.danger = false,
    this.compact = false,
    this.pulse = false,
  });

  @override
  Widget build(BuildContext context) {
    return ChunkyButton(
      onPressed: onPressed,
      variant: danger
          ? ChunkyVariant.danger
          : secondary
              ? ChunkyVariant.secondary
              : ChunkyVariant.primary,
      height: compact ? AppSize.buttonCompact : AppSize.button,
      pulse: pulse,
      primarySound: !secondary,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.x2),
      semanticLabel: label,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 20 : 22),
            const SizedBox(width: AppSpace.x1),
          ],
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}

/// Toolbar icon button (48 dp touch target, chunky).
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  const RoundIconButton(
      {super.key,
      required this.icon,
      required this.tooltip,
      required this.onPressed});

  @override
  Widget build(BuildContext context) =>
      ChunkyIconButton(icon: icon, tooltip: tooltip, onPressed: onPressed);
}

/// Large game-mode card: two horse portraits, a title and a short hint.
class ModeCard extends StatelessWidget {
  final String label;
  final String hint;
  final Widget left, right;
  final bool primary;
  final VoidCallback onPressed;
  const ModeCard({
    super.key,
    required this.label,
    required this.hint,
    required this.left,
    required this.right,
    required this.onPressed,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) => ChunkyButton(
        onPressed: onPressed,
        variant: primary ? ChunkyVariant.primary : ChunkyVariant.secondary,
        height: AppSize.modeCard,
        radius: AppRadius.lgAll,
        pulse: primary,
        primarySound: primary,
        padding: const EdgeInsets.all(AppSpace.x1),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [left, const SizedBox(width: AppSpace.x1), right],
            ),
            const SizedBox(height: AppSpace.x1),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                    color: primary
                        ? AppColors.onAccent
                        : AppColors.textSecondary)),
          ],
        ),
      );
}

/// Section panel: chunky flat slab, 16 px padding.
class Panel extends StatelessWidget {
  final Widget child;
  const Panel({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ChunkyBox(child: child);
}

/// Original procedural horse-head avatar in a player's colour (flat).
class HorseAvatar extends StatelessWidget {
  final PlayerColor color;
  final double size;
  final bool robot;
  const HorseAvatar(
      {super.key, required this.color, this.size = 48, this.robot = false});

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size), painter: _AvatarPainter(color, robot));
}

class _AvatarPainter extends CustomPainter {
  final PlayerColor color;
  final bool robot;
  _AvatarPainter(this.color, this.robot);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final main = LudoPalette.of(color);
    final dark = LudoPalette.darkOf(color);
    final c = Offset(s / 2, s / 2);
    canvas.drawCircle(c, s / 2, Paint()..color = LudoPalette.lightOf(color));

    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: s / 2)));
    // Neck.
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.34, s * 0.5, s * 0.32, s * 0.6),
            Radius.circular(s * 0.14)),
        Paint()..color = main);
    // Ears.
    for (final sx in [-1.0, 1.0]) {
      final p = Path()
        ..moveTo(s / 2 + sx * s * 0.1, s * 0.3)
        ..lineTo(s / 2 + sx * s * 0.2, s * 0.08)
        ..lineTo(s / 2 + sx * s * 0.25, s * 0.32)
        ..close();
      canvas.drawPath(p, Paint()..color = main);
    }
    // Head and snout.
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(s / 2, s * 0.44), width: s * 0.5, height: s * 0.42),
        Paint()..color = main);
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(s / 2, s * 0.6), width: s * 0.36, height: s * 0.24),
        Paint()..color = Color.lerp(main, LudoPalette.white, 0.35)!);
    // Mane tuft.
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(s / 2, s * 0.25), width: s * 0.16, height: s * 0.12),
        Paint()..color = dark);
    // Eyes.
    for (final sx in [-1.0, 1.0]) {
      final e = Offset(s / 2 + sx * s * 0.12, s * 0.42);
      canvas.drawCircle(e, s * 0.07, Paint()..color = LudoPalette.white);
      canvas.drawCircle(e + Offset(sx * s * 0.015, s * 0.01), s * 0.04,
          Paint()..color = LudoPalette.ink);
    }
    final np = Paint()..color = dark;
    canvas.drawCircle(Offset(s * 0.44, s * 0.6), s * 0.022, np);
    canvas.drawCircle(Offset(s * 0.56, s * 0.6), s * 0.022, np);
    if (robot) {
      // A small antenna marks computer players.
      final ap = Paint()
        ..color = LudoPalette.ink
        ..strokeWidth = s * 0.035
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(s / 2, s * 0.2), Offset(s / 2, s * 0.07), ap);
      canvas.drawCircle(
          Offset(s / 2, s * 0.07), s * 0.045, Paint()..color = LudoPalette.ink);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AvatarPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.robot != robot;
}

/// Festive falling confetti in solid colours: ribbons, dots, triangles and
/// little stars, swaying and spinning. [calm] shows fewer, slower pieces.
class ConfettiPainter extends CustomPainter {
  final Animation<double> t;
  final bool calm;
  final List<_Flake> _flakes;
  final Path _path = Path();
  final Paint _p = Paint();
  ConfettiPainter(this.t, {this.calm = false})
      : _flakes = List.generate(calm ? 24 : 80, (i) => _Flake(math.Random(i))),
        super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final time = t.value * (calm ? 6 : 20);
    for (final f in _flakes) {
      final y = ((f.y0 + time * f.speed) % 1.2 - 0.1) * size.height;
      final x = (f.x0 + math.sin(time * f.sway + f.phase) * 0.03) * size.width;
      _p.color = f.color;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(time * f.spin);
      // Flip on one axis to fake a tumbling piece of paper (still flat).
      canvas.scale(math.cos(time * f.flip + f.phase), 1);
      final s = f.size;
      switch (f.shape) {
        case 0:
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(
                      center: Offset.zero, width: s * 1.6, height: s * 0.7),
                  const Radius.circular(1.5)),
              _p);
          break;
        case 1:
          canvas.drawCircle(Offset.zero, s * 0.5, _p);
          break;
        case 2:
          _path
            ..reset()
            ..moveTo(0, -s * 0.6)
            ..lineTo(s * 0.55, s * 0.45)
            ..lineTo(-s * 0.55, s * 0.45)
            ..close();
          canvas.drawPath(_path, _p);
          break;
        default:
          canvas.drawPath(starPath(Offset.zero, s * 0.7, into: _path), _p);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter oldDelegate) => oldDelegate.calm != calm;
}

class _Flake {
  final double x0, y0, speed, sway, phase, spin, flip, size;
  final int shape;
  final Color color;
  _Flake(math.Random r)
      : x0 = r.nextDouble(),
        y0 = r.nextDouble(),
        speed = 0.035 + r.nextDouble() * 0.04,
        sway = 0.6 + r.nextDouble() * 1.2,
        phase = r.nextDouble() * 6,
        spin = r.nextDouble() * 2 - 1,
        flip = 1 + r.nextDouble() * 3,
        size = 7 + r.nextDouble() * 6,
        shape = r.nextInt(4),
        color = [
          ...LudoPalette.player,
          AppColors.accent,
          AppColors.textPrimary
        ][r.nextInt(6)];
}
