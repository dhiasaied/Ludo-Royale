import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../game/constants.dart';
import '../../render/dice_painter.dart';
import '../../render/scene.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../strings.dart';
import 'common.dart';

const _titlePadding =
    EdgeInsets.fromLTRB(AppSpace.x3, AppSpace.x3, AppSpace.x3, AppSpace.x2);

Future<void> showRulesDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      titlePadding: _titlePadding,
      title: const Text(Strings.rules),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < Strings.rulesText.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.x1),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: AppRadius.smAll,
                          border: Border.all(
                              color: AppColors.accentEdge, width: 1.5),
                        ),
                        child: Text('${i + 1}',
                            style: AppFonts.fredoka(13, 650,
                                color: AppColors.onAccent)),
                      ),
                      const SizedBox(width: AppSpace.x2),
                      Expanded(
                          child:
                              Text(Strings.rulesText[i], style: AppText.body)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        SizedBox(
          width: 140,
          child: RoyalButton(
              label: Strings.close,
              compact: true,
              onPressed: () => Navigator.pop(ctx)),
        ),
      ],
    ),
  );
}

Future<void> showSettingsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Consumer<AppState>(
      builder: (ctx, app, _) {
        final s = app.settings;
        Widget sw(String label, bool value, void Function(bool) set,
                IconData icon) =>
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(icon),
              title: Text(label),
              value: value,
              onChanged: (v) => app.update((st) => set(v)),
            );
        return AlertDialog(
          titlePadding: _titlePadding,
          title: const Text(Strings.settings),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                sw(Strings.sound, s.sound, (v) => s.sound = v,
                    Icons.volume_up_rounded),
                sw(Strings.haptics, s.haptics, (v) => s.haptics = v,
                    Icons.vibration_rounded),
                sw(Strings.autoMove, s.autoSingleMove,
                    (v) => s.autoSingleMove = v, Icons.bolt_rounded),
                sw(Strings.turnTimer, s.turnTimer, (v) => s.turnTimer = v,
                    Icons.timer_rounded),
                sw(Strings.reduceMotion, s.reduceMotion,
                    (v) => s.reduceMotion = v, Icons.motion_photos_off_rounded),
                const Divider(height: AppSpace.x3),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(Strings.diceStyle, style: AppText.label),
                ),
                const SizedBox(height: AppSpace.x1),
                Wrap(
                  spacing: AppSpace.x1,
                  runSpacing: AppSpace.x1,
                  children: [
                    for (var i = 0; i < DiceStyles.all.length; i++)
                      _DiceStyleTile(
                        index: i,
                        selected: s.diceStyle == i,
                        onTap: () => app.update((st) => st.diceStyle = i),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            SizedBox(
              width: 140,
              child: RoyalButton(
                  label: Strings.close,
                  compact: true,
                  onPressed: () => Navigator.pop(ctx)),
            ),
          ],
        );
      },
    ),
  );
}

/// One die look in the Settings picker.
class _DiceStyleTile extends StatelessWidget {
  final int index;
  final bool selected;
  final VoidCallback onTap;
  const _DiceStyleTile(
      {required this.index, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final style = DiceStyles.of(index);
    final dice = DiceVisual()
      ..value = 5
      ..style = index
      ..color = PlayerColor.blue;
    return Tooltip(
      message: style.name,
      child: Semantics(
        button: true,
        selected: selected,
        label: style.name,
        excludeSemantics: true,
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () {
              uiFeedback(context);
              onTap();
            },
            child: AnimatedContainer(
              duration: AppMotion.fast,
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(AppSpace.half),
              decoration: BoxDecoration(
                color: selected ? AppColors.surfaceRaised : AppColors.surface,
                borderRadius: AppRadius.mdAll,
                border: Border.all(
                    color: selected ? AppColors.accent : AppColors.border,
                    width: selected ? AppSize.borderActive : AppSize.border),
              ),
              child: CustomPaint(painter: DicePainter.preview(dice)),
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool> showExitDialog(BuildContext context) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      titlePadding: _titlePadding,
      title: const Text(Strings.exitTitle),
      content: const Text(Strings.exitBody, style: AppText.bodyMuted),
      actionsAlignment: MainAxisAlignment.end,
      actions: [
        SizedBox(
          width: 120,
          child: RoyalButton(
              label: Strings.cancel,
              secondary: true,
              compact: true,
              onPressed: () => Navigator.pop(ctx, false)),
        ),
        SizedBox(
          width: 120,
          child: RoyalButton(
              label: Strings.exit,
              danger: true,
              compact: true,
              onPressed: () => Navigator.pop(ctx, true)),
        ),
      ],
    ),
  );
  return r ?? false;
}
