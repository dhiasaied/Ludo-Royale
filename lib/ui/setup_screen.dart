import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../game/constants.dart';
import '../game/engine.dart';
import '../theme/app_theme.dart';
import '../state/app_state.dart';
import 'game_screen.dart';
import 'strings.dart';
import 'widgets/common.dart';

/// Seat type on the setup screen.
enum SeatType { human, ai, off }

/// Match setup: game type (Classic or Quick), number of players, and one row
/// per colour with its name, human/computer switch and computer level.
class SetupScreen extends StatefulWidget {
  final bool vsComputer;
  const SetupScreen({super.key, required this.vsComputer});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late List<SeatType> _seats;
  final List<AiLevel> _levels = List.filled(4, AiLevel.medium);
  late final List<TextEditingController> _names;
  bool _quick = false;
  bool _toEnd = true;

  @override
  void initState() {
    super.initState();
    _seats = widget.vsComputer
        ? [SeatType.human, SeatType.ai, SeatType.ai, SeatType.ai]
        : [SeatType.human, SeatType.off, SeatType.human, SeatType.off];
    final saved = context.read<AppState>().settings.names;
    _names = [
      for (var i = 0; i < 4; i++) TextEditingController(text: saved[i])
    ];
  }

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  int get _active => _seats.where((s) => s != SeatType.off).length;
  int get _humans => _seats.where((s) => s == SeatType.human).length;
  int get _computers => _seats.where((s) => s == SeatType.ai).length;

  String? get _error {
    if (_active < 2) return Strings.needTwo;
    if (_humans == 0) return Strings.needHuman;
    return null;
  }

  /// Preset for the number of players, counted from the first human's colour
  /// (two players sit opposite each other).
  void _setCount(int n) {
    uiFeedback(context);
    setState(() {
      final me = _seats.indexOf(SeatType.human).clamp(0, 3);
      final order = [
        for (final k in n == 2 ? [0, 2] : List.generate(n, (k) => k))
          (me + k) % 4
      ];
      for (var i = 0; i < 4; i++) {
        if (!order.contains(i)) {
          _seats[i] = SeatType.off;
        } else if (_seats[i] == SeatType.off) {
          _seats[i] = widget.vsComputer ? SeatType.ai : SeatType.human;
        }
      }
      if (_humans == 0) _seats[order.first] = SeatType.human;
    });
  }

  /// Human -> Computer -> Off -> Human.
  void _cycleSeat(int i) {
    uiFeedback(context);
    setState(() => _seats[i] = SeatType.values[(_seats[i].index + 1) % 3]);
  }

  void _start() {
    final app = context.read<AppState>();
    final names = [for (final c in _names) c.text.trim()];
    app.update((s) => s.names = names);
    final config = GameConfig(
      players: [
        for (var i = 0; i < 4; i++)
          if (_seats[i] != SeatType.off)
            PlayerSlot(
              PlayerColor.values[i],
              _seats[i] == SeatType.human ? PlayerKind.human : PlayerKind.ai,
              _levels[i],
              names[i].isEmpty ? null : names[i],
            ),
      ],
      quickMode: _quick,
      playToEnd: _toEnd,
    );
    app.storage.clearGame();
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => GameScreen.create(app, LudoEngine(config))));
  }

  @override
  Widget build(BuildContext context) {
    final err = _error;
    Widget section(String title, Widget child, {Widget? trailing}) => Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: AppText.title)),
                  if (trailing != null) trailing,
                ],
              ),
              const SizedBox(height: AppSpace.x2),
              child,
            ],
          ),
        );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.x1, AppSpace.x1, AppSpace.x2, AppSpace.x1),
              child: Row(
                children: [
                  RoundIconButton(
                    tooltip: Strings.back,
                    onPressed: () => Navigator.pop(context),
                    icon: Icons.arrow_back_rounded,
                  ),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(Strings.setupTitle, style: AppText.headline),
                        Text(
                            widget.vsComputer
                                ? Strings.vsComputer
                                : Strings.local,
                            style: AppText.bodyMuted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpace.x2),
                    children: [
                      Entrance(
                        index: 0,
                        child: section(
                          Strings.game,
                          IntrinsicHeight(
                              child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _GameTypeCard(
                                  title: Strings.classic,
                                  hint: Strings.classicHint,
                                  horsesOut: 0,
                                  selected: !_quick,
                                  onTap: () => setState(() => _quick = false),
                                ),
                              ),
                              const SizedBox(width: AppSpace.x2),
                              Expanded(
                                child: _GameTypeCard(
                                  title: Strings.quick,
                                  hint: Strings.quickHint,
                                  horsesOut: 1,
                                  selected: _quick,
                                  onTap: () => setState(() => _quick = true),
                                ),
                              ),
                            ],
                          )),
                        ),
                      ),
                      const SizedBox(height: AppSpace.x2),
                      Entrance(
                        index: 1,
                        child: section(
                          Strings.players,
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  for (final n in const [2, 3, 4]) ...[
                                    if (n > 2)
                                      const SizedBox(width: AppSpace.x1),
                                    Expanded(
                                      child: _CountChip(
                                        count: n,
                                        selected: _active == n,
                                        onTap: () => _setCount(n),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: AppSpace.x2),
                              for (var i = 0; i < 4; i++) _seatRow(i),
                            ],
                          ),
                          trailing: TagChip(
                            text: Strings.computers(_computers, _active)
                                .toUpperCase(),
                            color: AppColors.surfaceRaised,
                            textColor: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.x2),
                      Entrance(
                        index: 2,
                        child: Panel(
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(Strings.playToEnd),
                            subtitle: const Text(Strings.playToEndHint),
                            value: _toEnd,
                            onChanged: (v) => setState(() => _toEnd = v),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.x3, AppSpace.x2, AppSpace.x3, AppSpace.x2),
              decoration: const BoxDecoration(
                color: AppColors.background,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                children: [
                  AnimatedSize(
                    alignment: Alignment.topCenter,
                    duration: AppMotion.fast,
                    child: err == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(bottom: AppSpace.x1),
                            child: Text(err,
                                textAlign: TextAlign.center,
                                style: AppText.caption
                                    .copyWith(color: AppColors.danger)),
                          ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: SizedBox(
                      width: double.infinity,
                      child: RoyalButton(
                          label: Strings.play,
                          icon: Icons.play_arrow_rounded,
                          pulse: true,
                          onPressed: err == null ? _start : null),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _seatRow(int i) {
    final color = PlayerColor.values[i];
    final seat = _seats[i];
    final off = seat == SeatType.off;
    final roleLabel = switch (seat) {
      SeatType.human => Strings.human,
      SeatType.ai => Strings.computer,
      SeatType.off => Strings.off,
    };
    return Padding(
      padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpace.x1),
      child: AnimatedOpacity(
        duration: AppMotion.fast,
        opacity: off ? 0.5 : 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                HorseAvatar(color: color, size: 40, robot: seat == SeatType.ai),
                const SizedBox(width: AppSpace.x1),
                Expanded(
                  child: TextField(
                    controller: _names[i],
                    enabled: !off,
                    maxLength: 12,
                    textCapitalization: TextCapitalization.words,
                    style: AppText.label,
                    decoration: InputDecoration(
                      isDense: true,
                      counterText: '',
                      hintText: Strings.colorName(color),
                      filled: true,
                      fillColor: AppColors.surfaceEdge,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.x2, vertical: 12),
                      border: OutlineInputBorder(
                          borderRadius: AppRadius.smAll,
                          borderSide: BorderSide(
                              color: LudoPalette.of(color),
                              width: AppSize.border)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: AppRadius.smAll,
                          borderSide: BorderSide(
                              color: LudoPalette.of(color),
                              width: AppSize.border)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: AppRadius.smAll,
                          borderSide: BorderSide(
                              color: LudoPalette.of(color),
                              width: AppSize.borderActive)),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.x1),
                SizedBox(
                  width: 118,
                  child: ChunkyButton(
                    onPressed: () => _cycleSeat(i),
                    variant: seat == SeatType.human
                        ? ChunkyVariant.primary
                        : ChunkyVariant.secondary,
                    height: AppSize.buttonCompact - 4,
                    depth: AppDepth.chip,
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.x1),
                    semanticLabel: '${Strings.colorName(color)}: $roleLabel',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                            switch (seat) {
                              SeatType.human => Icons.person_rounded,
                              SeatType.ai => Icons.smart_toy_rounded,
                              SeatType.off => Icons.block_rounded,
                            },
                            size: 18),
                        const SizedBox(width: AppSpace.half),
                        Flexible(
                          child: Text(roleLabel,
                              style: AppText.labelSmall,
                              overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (seat == SeatType.ai) ...[
              const SizedBox(height: AppSpace.x1),
              Row(
                children: [
                  const SizedBox(width: 48),
                  const SizedBox(
                      width: 44,
                      child: Text(Strings.difficulty, style: AppText.caption)),
                  Expanded(
                    child: SegmentedButton<AiLevel>(
                      showSelectedIcon: false,
                      segments: [
                        for (final l in AiLevel.values)
                          ButtonSegment(
                              value: l, label: Text(Strings.level(l))),
                      ],
                      selected: {_levels[i]},
                      onSelectionChanged: (s) =>
                          setState(() => _levels[i] = s.first),
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        padding: WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: AppSpace.half)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (i < 3) const Divider(height: AppSpace.x2),
          ],
        ),
      ),
    );
  }
}

/// "2P" / "3P" / "4P" preset chip.
class _CountChip extends StatelessWidget {
  final int count;
  final bool selected;
  final VoidCallback onTap;
  const _CountChip(
      {required this.count, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => ChunkyButton(
        onPressed: onTap,
        feedback: false,
        variant: selected ? ChunkyVariant.primary : ChunkyVariant.secondary,
        height: AppSize.buttonCompact - 4,
        depth: AppDepth.chip,
        radius: BorderRadius.circular(AppRadius.pill),
        semanticLabel: '$count ${Strings.players}',
        child: Text(Strings.countChip(count)),
      );
}

/// Selectable game type card with a small stable illustration: how many
/// horses start outside.
class _GameTypeCard extends StatelessWidget {
  final String title;
  final String hint;
  final int horsesOut;
  final bool selected;
  final VoidCallback onTap;
  const _GameTypeCard({
    required this.title,
    required this.hint,
    required this.horsesOut,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $hint',
      excludeSemantics: true,
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            uiFeedback(context);
            onTap();
          },
          child: AnimatedContainer(
            duration: AppMotion.fast,
            padding: const EdgeInsets.all(AppSpace.x2),
            decoration: BoxDecoration(
              color: selected ? AppColors.surfaceRaised : AppColors.surfaceEdge,
              borderRadius: AppRadius.mdAll,
              border: Border.all(
                  color: selected ? AppColors.accent : AppColors.border,
                  width: selected ? AppSize.borderActive : AppSize.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        size: 22,
                        color: selected
                            ? AppColors.accent
                            : AppColors.textSecondary),
                    const SizedBox(width: AppSpace.x1),
                    Expanded(
                      child: Text(title,
                          style: AppText.label,
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.x1),
                Row(
                  children: [
                    for (var k = 0; k < 4; k++)
                      Container(
                        width: 14,
                        height: 14,
                        margin: const EdgeInsets.only(right: AppSpace.half),
                        decoration: BoxDecoration(
                          color: k < horsesOut
                              ? AppColors.accent
                              : AppColors.textDisabled,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.x1),
                Text(hint, style: AppText.caption, maxLines: 3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
