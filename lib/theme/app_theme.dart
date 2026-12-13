// Ludo Royale design system: the single place for colours, typography,
// spacing, corner radii, shadows and motion. Every screen and the 3D
// renderer read their styles from here, so the look can be changed in one
// file. Flat design: solid colours only, no gradients anywhere.

import 'package:flutter/material.dart';

import '../game/constants.dart';

// --------------------------------------------------------------- colours

/// Interface colours: a deep royal-indigo background, one vivid accent
/// (royal gold) and darker "edge" tints that give buttons and cards their
/// chunky, flat 3D look without any gradient.
class AppColors {
  static const background = Color(0xFF16133A);
  static const surface = Color(0xFF242058);
  static const surfaceRaised = Color(0xFF2F2A6B);
  static const surfaceEdge = Color(0xFF0D0B29);
  static const border = Color(0xFF3B3684);
  static const borderStrong = Color(0xFF5149A6);

  static const textPrimary = Color(0xFFFFFAF0);
  static const textSecondary = Color(0xFFBDB7E6);
  static const textDisabled = Color(0xFF7A73A8);

  /// The single accent colour (primary actions, focus, selection).
  static const accent = Color(0xFFFFC233);
  static const accentEdge = Color(0xFFD08600);
  static const accentPressed = Color(0xFFF5B51F);
  static const onAccent = Color(0xFF2B1800);

  static const danger = Color(0xFFFF5D63);
  static const dangerEdge = Color(0xFFB8323A);
  static const onDanger = Color(0xFFFFFFFF);

  static const scrim = Color(0xD90A0826);

  /// Soft translucent tints for the floating menu decorations.
  static const decorAlpha = 0.16;
}

/// Game colours: players, board and 3D materials.
class LudoPalette {
  /// Slightly desaturated, harmonised player colours.
  static const List<Color> player = [
    Color(0xFFFF5A5F), // red
    Color(0xFF2FC57A), // green
    Color(0xFFFFD23F), // yellow
    Color(0xFF4A8BFF), // blue
  ];

  static const List<Color> playerDark = [
    Color(0xFFC23440),
    Color(0xFF1E8A53),
    Color(0xFFC79A10),
    Color(0xFF2E5FC7),
  ];

  static const List<Color> playerLight = [
    Color(0xFFFFD3D5),
    Color(0xFFC6F0DA),
    Color(0xFFFFF0B8),
    Color(0xFFD2E2FF),
  ];

  static Color of(PlayerColor c) => player[c.index];
  static Color darkOf(PlayerColor c) => playerDark[c.index];
  static Color lightOf(PlayerColor c) => playerLight[c.index];

  // Board.
  static const boardBase = Color(0xFFEDE6D9);
  static const boardCell = Color(0xFFF8F5EE);
  static const boardLine = Color(0xFFD9CFBE);
  static const frame = Color(0xFFC49A5A); // flat brass/wood frame
  static const frameDark = Color(0xFF8E6B38);
  static const plinth = Color(0xFF2A2F3E);
  static const fence = Color(0xFFF4EFE6);
  static const star = Color(0xFFD9A93A);
  static const ink = Color(0xFF1B1F2A);

  // Horse details.
  static const saddle = Color(0xFFD9A93A);
  static const eyeWhite = Color(0xFFFFFFFF);
  static const pupil = Color(0xFF1B1F2A);
  static const hoof = Color(0xFF4A3828);

  // Die: three flat face tints (lit, mid, shade) and its edge line.
  static const diceFaces = [
    Color(0xFFFFFFFF),
    Color(0xFFE7E9EF),
    Color(0xFFCDD2DC)
  ];
  static const dicePip = Color(0xFF14161D);
  static const diceEdge = Color(0x1F1B1F2A);

  /// Flat contact shadow under horses, die and podium.
  static const groundShadow = Color(0x2E000000);
  static const white = Color(0xFFFFFFFF);

  // Podium.
  static const podium = [
    Color(0xFFD9A93A),
    Color(0xFFB9C0CC),
    Color(0xFFC08457)
  ];

  /// Home-progress dot.
  static const gold = star;
  static const goldDark = frameDark;
}

/// One look for the die: three flat face tints (lit, mid, shade) and the pip
/// colour. A null [pip] uses the current player's dark colour.
class DiceStyle {
  final String name;
  final List<Color> faces;
  final Color? pip;
  const DiceStyle(this.name, this.faces, this.pip);
}

/// The die looks offered in Settings. The first one is the default.
class DiceStyles {
  static const all = [
    DiceStyle('Classic', LudoPalette.diceFaces, LudoPalette.dicePip),
    DiceStyle(
        'Royal Gold',
        [Color(0xFFFFC233), Color(0xFFF0AE14), Color(0xFFD08600)],
        Color(0xFF1A1640)),
    DiceStyle(
        'Midnight',
        [Color(0xFF3B3684), Color(0xFF2F2A6B), Color(0xFF242058)],
        Color(0xFFFFC233)),
    DiceStyle('Ruby', [Color(0xFFFF5A5F), Color(0xFFE5474D), Color(0xFFC23440)],
        Color(0xFFFFFFFF)),
    DiceStyle(
        'Emerald',
        [Color(0xFF2FC57A), Color(0xFF25A866), Color(0xFF1E8A53)],
        Color(0xFFFFFFFF)),
    DiceStyle('Team Colour', LudoPalette.diceFaces, null),
  ];

  static DiceStyle of(int i) => all[i.clamp(0, all.length - 1)];
}

// --------------------------------------------------------------- layout

/// Spacing on an 8 px grid.
class AppSpace {
  static const double half = 4;
  static const double x1 = 8;
  static const double x2 = 16;
  static const double x3 = 24;
  static const double x4 = 32;
  static const double x5 = 40;
  static const double x6 = 48;
}

/// Corner radii (generous, friendly corners).
class AppRadius {
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 28;
  static const double pill = 999;

  static BorderRadius get smAll => BorderRadius.circular(sm);
  static BorderRadius get mdAll => BorderRadius.circular(md);
  static BorderRadius get lgAll => BorderRadius.circular(lg);
  static BorderRadius get xlAll => BorderRadius.circular(xl);
}

/// Depth of the darker bottom edge on "chunky" buttons and cards.
class AppDepth {
  static const double button = 6;
  static const double icon = 4;
  static const double card = 5;
  static const double chip = 3;
}

/// Soft, discreet shadows (solid colour, blurred; never a gradient fill).
class AppShadows {
  static const List<BoxShadow> soft = [
    BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 6)),
  ];
  static const List<BoxShadow> subtle = [
    BoxShadow(color: Color(0x30000000), blurRadius: 8, offset: Offset(0, 3)),
  ];

  /// Shadow under a chunky button; [press] 0..1 pulls it in.
  static List<BoxShadow> chunky(double press) => [
        BoxShadow(
            color: const Color(0x38000000),
            blurRadius: 10 - 6 * press,
            offset: Offset(0, 6 - 5 * press)),
      ];
}

/// Motion: durations and curves for every animation in the app.
class AppMotion {
  static const fast = Duration(milliseconds: 200);
  static const normal = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 300);
  static const Curve curve = Curves.easeOutCubic;

  // Buttons.
  static const press = Duration(milliseconds: 90);
  static const release = Duration(milliseconds: 420);
  static const hover = Duration(milliseconds: 150);
  static const Curve pressCurve = Curves.easeOut;
  static const Curve releaseCurve = ElasticOutCurve(0.55);
  static const double pressScale = 0.95;
  static const double hoverLift = 2;

  // Staggered entrance of lists of buttons.
  static const entrance = Duration(milliseconds: 280);
  static const stagger = Duration(milliseconds: 70);
  static const double entranceSlide = 0.25; // fraction of own height

  // Gentle pulse on the main call to action.
  static const pulse = Duration(milliseconds: 1400);
  static const double pulseScale = 1.035;

  // Page transitions.
  static const page = Duration(milliseconds: 300);

  // Splash.
  static const splash = Duration(milliseconds: 1900);

  // Player card "your turn" bounce and idle die hop.
  static const bounce = Duration(milliseconds: 520);
  static const diceHop = Duration(milliseconds: 1100);

  // Podium.
  static const podiumRise = Duration(milliseconds: 1600);
}

/// Standard sizes.
class AppSize {
  static const double button = 52;
  static const double buttonCompact = 48;
  static const double modeCard = 128;
  static const double touch = 48;
  static const double border = 1.5;
  static const double borderActive = 2.5;
}

// --------------------------------------------------------------- type

/// Font families: Fredoka (bundled, rounded) for titles, buttons and labels;
/// the platform font for running text.
class AppFonts {
  static const display = 'Fredoka';

  /// Fredoka is a variable font: weight is set through the 'wght' axis.
  static TextStyle fredoka(double size, double weight,
          {Color color = AppColors.textPrimary,
          double height = 1.15,
          double letterSpacing = 0}) =>
      TextStyle(
        fontFamily: display,
        fontSize: size,
        fontWeight: _weight(weight),
        fontVariations: [FontVariation('wght', weight)],
        height: height,
        letterSpacing: letterSpacing,
        color: color,
      );

  static FontWeight _weight(double w) => w >= 650
      ? FontWeight.w700
      : w >= 550
          ? FontWeight.w600
          : w >= 450
              ? FontWeight.w500
              : FontWeight.w400;
}

/// Typography hierarchy: logo > display > headline > title > label > body >
/// caption.
class AppText {
  static final logo =
      AppFonts.fredoka(44, 700, height: 1.0, letterSpacing: 0.5);
  static final display = AppFonts.fredoka(36, 700, height: 1.1);
  static final headline = AppFonts.fredoka(26, 650, height: 1.15);
  static final title = AppFonts.fredoka(20, 600, height: 1.2);
  static final label =
      AppFonts.fredoka(17, 600, height: 1.2, letterSpacing: 0.2);
  static final labelSmall = AppFonts.fredoka(14, 600, height: 1.2);
  static const body = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: AppColors.textPrimary);
  static const bodyMuted = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.4,
      color: AppColors.textSecondary);
  static const caption = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: AppColors.textSecondary);
}

// --------------------------------------------------------------- theme

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.accent,
    onPrimary: AppColors.onAccent,
    secondary: AppColors.accent,
    onSecondary: AppColors.onAccent,
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    surfaceTint: Colors.transparent,
    outline: AppColors.border,
    outlineVariant: AppColors.border,
    error: AppColors.danger,
    secondaryContainer: AppColors.surfaceRaised,
    onSecondaryContainer: AppColors.textPrimary,
  );
  final shape = RoundedRectangleBorder(borderRadius: AppRadius.mdAll);
  WidgetStateProperty<Color?> overlay(Color c) =>
      WidgetStateProperty.resolveWith((s) {
        if (s.contains(WidgetState.pressed)) return c.withValues(alpha: 0.16);
        if (s.contains(WidgetState.hovered)) return c.withValues(alpha: 0.08);
        if (s.contains(WidgetState.focused)) return c.withValues(alpha: 0.12);
        return null;
      });

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    splashFactory: InkRipple.splashFactory,
    textTheme: TextTheme(
      displaySmall: AppText.display,
      headlineSmall: AppText.headline,
      titleLarge: AppText.headline,
      titleMedium: AppText.title,
      bodyLarge: AppText.body,
      bodyMedium: AppText.body,
      bodySmall: AppText.caption,
      labelLarge: AppText.label,
    ),
    iconTheme: const IconThemeData(color: AppColors.textPrimary, size: 22),
    dividerTheme: const DividerThemeData(
        color: AppColors.border, thickness: 1.5, space: AppSpace.x3),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, AppSize.button)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppSpace.x3)),
        shape: WidgetStatePropertyAll(shape),
        elevation: const WidgetStatePropertyAll(0),
        textStyle: WidgetStatePropertyAll(AppText.label),
        backgroundColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.disabled)) return AppColors.surfaceRaised;
          if (s.contains(WidgetState.pressed)) return AppColors.accentPressed;
          return AppColors.accent;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled)
                ? AppColors.textDisabled
                : AppColors.onAccent),
        overlayColor: overlay(Colors.white),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, AppSize.touch)),
        shape: WidgetStatePropertyAll(shape),
        textStyle: WidgetStatePropertyAll(AppText.label),
        foregroundColor: const WidgetStatePropertyAll(AppColors.textPrimary),
        overlayColor: overlay(Colors.white),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, AppSize.touch)),
        visualDensity: VisualDensity.compact,
        textStyle: WidgetStatePropertyAll(AppText.labelSmall),
        shape: WidgetStatePropertyAll(shape),
        side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.border, width: AppSize.border)),
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? AppColors.accent
                : AppColors.surfaceRaised),
        foregroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? AppColors.onAccent
                : AppColors.textSecondary),
        overlayColor: overlay(Colors.white),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? AppColors.onAccent
              : AppColors.textSecondary),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? AppColors.accent
              : AppColors.surfaceRaised),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? AppColors.accentEdge
              : AppColors.borderStrong),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.textSecondary,
      titleTextStyle: AppText.labelSmall.copyWith(fontSize: 16),
      subtitleTextStyle: AppText.bodyMuted.copyWith(fontSize: 13),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: AppRadius.xlAll,
          side:
              const BorderSide(color: AppColors.border, width: AppSize.border)),
      titleTextStyle: AppText.headline,
      contentTextStyle: AppText.body,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          borderRadius: AppRadius.smAll,
          border: Border.all(color: AppColors.border)),
      textStyle: AppText.caption.copyWith(color: AppColors.textPrimary),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surfaceRaised,
      contentTextStyle: AppText.body,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
    ),
    progressIndicatorTheme:
        const ProgressIndicatorThemeData(color: AppColors.accent),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeScalePageTransitionsBuilder(),
      TargetPlatform.iOS: FadeScalePageTransitionsBuilder(),
      TargetPlatform.macOS: FadeScalePageTransitionsBuilder(),
      TargetPlatform.windows: FadeScalePageTransitionsBuilder(),
      TargetPlatform.linux: FadeScalePageTransitionsBuilder(),
      TargetPlatform.fuchsia: FadeScalePageTransitionsBuilder(),
    }),
  );
}

/// Screen transition: fade plus a small scale-up and slide (300 ms).
class FadeScalePageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeScalePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    final a = CurvedAnimation(
        parent: animation,
        curve: AppMotion.curve,
        reverseCurve: Curves.easeInCubic);
    final out =
        CurvedAnimation(parent: secondaryAnimation, curve: AppMotion.curve);
    return FadeTransition(
      opacity: a,
      child: ScaleTransition(
        scale: Tween(begin: 0.96, end: 1.0).animate(a),
        child: SlideTransition(
          position:
              Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a),
          child: FadeTransition(
            opacity: Tween(begin: 1.0, end: 0.6).animate(out),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Flat panel decoration (solid face, thin border). Chunky slabs with a
/// darker bottom edge are built by ChunkyBox in ui/widgets/fx.dart.
BoxDecoration cardDecoration({Color? border, double borderWidth = 1.5}) =>
    BoxDecoration(
      color: AppColors.surface,
      borderRadius: AppRadius.lgAll,
      border: Border.all(color: border ?? AppColors.border, width: borderWidth),
    );

/// 0xAARRGGBB integer for [c] (for the renderer's packed colour buffers).
int argbOf(Color c) =>
    ((c.a * 255).round() << 24) |
    ((c.r * 255).round() << 16) |
    ((c.g * 255).round() << 8) |
    (c.b * 255).round();
