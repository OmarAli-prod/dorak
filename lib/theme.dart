import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'models/machine.dart';
import 'ui/glyphs.dart';

/// Brand anchor. Green means "free" and "you can act here"; nothing else.
const brandGreen = Color(0xFF7CB701);

/// Behind the camera feed in every theme: the viewfinder is always dark.
const cameraGround = Color(0xFF0B0C0B);

/// Competition-plate palette. Fills are flat; each has its own ink for text
/// and a readable on-color for content placed on top of the fill.
@immutable
class Plates extends ThemeExtension<Plates> {
  const Plates({
    required this.green,
    required this.yellow,
    required this.red,
    required this.blue,
    required this.onGreen,
    required this.onYellow,
    required this.onRed,
    required this.onBlue,
    required this.greenInk,
    required this.yellowInk,
    required this.redInk,
    required this.blueInk,
    required this.hairline,
    required this.sleeve,
  });

  final Color green, yellow, red, blue;
  final Color onGreen, onYellow, onRed, onBlue;
  final Color greenInk, yellowInk, redInk, blueInk;
  final Color hairline, sleeve;

  static const light = Plates(
    green: brandGreen,
    yellow: Color(0xFFF2C230),
    red: Color(0xFFD8342C),
    blue: Color(0xFF2F6FD6),
    onGreen: Color(0xFF10130E),
    onYellow: Color(0xFF1C1705),
    onRed: Color(0xFFFFFFFF),
    onBlue: Color(0xFFFFFFFF),
    greenInk: Color(0xFF466A00),
    yellowInk: Color(0xFF735400),
    redInk: Color(0xFFB0241D),
    blueInk: Color(0xFF2456AC),
    hairline: Color(0xFFDADDD4),
    sleeve: Color(0xFFB9BDB3),
  );

  static const dark = Plates(
    green: brandGreen,
    yellow: Color(0xFFF2C230),
    red: Color(0xFFE0473E),
    blue: Color(0xFF4A86EA),
    onGreen: Color(0xFF10130E),
    onYellow: Color(0xFF1C1705),
    onRed: Color(0xFFFFFFFF),
    onBlue: Color(0xFF0B1424),
    greenInk: Color(0xFF9BD62A),
    yellowInk: Color(0xFFF5CE55),
    redInk: Color(0xFFFF7A70),
    blueInk: Color(0xFF8DB4F5),
    hairline: Color(0xFF2E332E),
    sleeve: Color(0xFF555B53),
  );

  static Plates of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<Plates>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  /// Fill, on-fill and ink for a machine state.
  ({Color fill, Color on, Color ink}) status(MachineStatus s) => switch (s) {
    MachineStatus.free => (fill: green, on: onGreen, ink: greenInk),
    MachineStatus.busy => (fill: yellow, on: onYellow, ink: yellowInk),
    MachineStatus.queued => (fill: red, on: onRed, ink: redInk),
    // A dead plate: the sleeve's own grey, never a plate color.
    MachineStatus.outOfOrder =>
      sleeve.computeLuminance() > 0.3
          ? (fill: sleeve, on: onGreen, ink: const Color(0xFF575C54))
          : (fill: sleeve, on: Colors.white, ink: const Color(0xFFA6ABA2)),
  };

  Plates withSurfaces({required Color hairline, required Color sleeve}) =>
      Plates(
        green: green,
        yellow: yellow,
        red: red,
        blue: blue,
        onGreen: onGreen,
        onYellow: onYellow,
        onRed: onRed,
        onBlue: onBlue,
        greenInk: greenInk,
        yellowInk: yellowInk,
        redInk: redInk,
        blueInk: blueInk,
        hairline: hairline,
        sleeve: sleeve,
      );

  @override
  Plates copyWith() => this;

  @override
  Plates lerp(Plates? other, double t) => t < 0.5 ? this : (other ?? this);
}

String statusLabel(MachineStatus s) => switch (s) {
  MachineStatus.free => 'Free',
  MachineStatus.busy => 'In use',
  MachineStatus.queued => 'Queue',
  MachineStatus.outOfOrder => 'Out of order',
};

/// Shape glyph so state never depends on color alone.
DorakGlyph statusGlyph(MachineStatus s) => switch (s) {
  MachineStatus.free => DorakGlyph.ring,
  MachineStatus.busy => DorakGlyph.ringHalf,
  MachineStatus.queued => DorakGlyph.plateStack,
  MachineStatus.outOfOrder => DorakGlyph.close,
};

/// Archivo with its real variable axes; FontWeight alone does not move them.
TextStyle archivo(
  double size,
  FontWeight weight, {
  double width = 100,
  double? height,
  double? letterSpacing,
  bool tabular = false,
}) => TextStyle(
  fontFamily: 'Archivo',
  fontSize: size,
  fontWeight: weight,
  height: height,
  letterSpacing: letterSpacing,
  fontVariations: [
    FontVariation('wght', weight.value.toDouble()),
    FontVariation('wdth', width),
  ],
  fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
);

/// Condensed stamped numerals, like "20 KG" on a plate rim.
TextStyle stamp(double size, {Color? color}) => archivo(
  size,
  FontWeight.w800,
  width: 62,
  height: 0.95,
  letterSpacing: 0,
  tabular: true,
).copyWith(color: color);

ThemeData buildTheme(Brightness brightness, {bool amoled = false}) {
  final dark = brightness == Brightness.dark;
  final black = dark && amoled;
  final plates = black
      ? Plates.dark.withSurfaces(
          hairline: const Color(0xFF222522),
          sleeve: const Color(0xFF4A4F48),
        )
      : dark
      ? Plates.dark
      : Plates.light;
  final ink = dark ? const Color(0xFFEDEFE8) : const Color(0xFF141613);
  final muted = dark ? const Color(0xFFA6ABA2) : const Color(0xFF575C54);
  final ground = black
      ? const Color(0xFF000000)
      : dark
      ? const Color(0xFF121412)
      : const Color(0xFFF2F3EE);
  // AMOLED keeps every surface near black so few pixels are lit.
  Color tone(Color dim, Color light, Color oled) =>
      black ? oled : (dark ? dim : light);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: brandGreen,
        brightness: brightness,
      ).copyWith(
        primary: brandGreen,
        onPrimary: plates.onGreen,
        primaryContainer: brandGreen,
        onPrimaryContainer: plates.onGreen,
        secondary: plates.blue,
        onSecondary: plates.onBlue,
        tertiary: plates.yellow,
        onTertiary: plates.onYellow,
        error: plates.redInk,
        onError: dark ? const Color(0xFF1A0706) : Colors.white,
        errorContainer: plates.red.withValues(alpha: dark ? 0.22 : 0.12),
        onErrorContainer: plates.redInk,
        surface: ground,
        onSurface: ink,
        onSurfaceVariant: muted,
        surfaceContainerLowest: tone(
          const Color(0xFF0D0F0D),
          const Color(0xFFFFFFFF),
          const Color(0xFF000000),
        ),
        surfaceContainerLow: tone(
          const Color(0xFF171A17),
          const Color(0xFFFAFAF7),
          const Color(0xFF0B0C0B),
        ),
        surfaceContainer: tone(
          const Color(0xFF1B1E1B),
          const Color(0xFFF7F8F4),
          const Color(0xFF000000),
        ),
        surfaceContainerHigh: tone(
          const Color(0xFF232723),
          const Color(0xFFEBEDE6),
          const Color(0xFF151715),
        ),
        surfaceContainerHighest: tone(
          const Color(0xFF2B302B),
          const Color(0xFFE2E5DC),
          const Color(0xFF1E211E),
        ),
        outline: dark ? const Color(0xFF6E746B) : const Color(0xFF8B9087),
        outlineVariant: plates.hairline,
        inverseSurface: dark
            ? const Color(0xFFEDEFE8)
            : const Color(0xFF1B1E1B),
        onInverseSurface: dark
            ? const Color(0xFF141613)
            : const Color(0xFFEDEFE8),
        surfaceTint: Colors.transparent,
      );

  final text = TextTheme(
    displaySmall: stamp(44),
    headlineLarge: archivo(32, FontWeight.w800, width: 88, letterSpacing: -0.6),
    headlineMedium: archivo(
      28,
      FontWeight.w800,
      width: 88,
      letterSpacing: -0.5,
    ),
    headlineSmall: archivo(24, FontWeight.w800, width: 92, letterSpacing: -0.3),
    titleLarge: archivo(20, FontWeight.w700, letterSpacing: -0.2),
    titleMedium: archivo(16, FontWeight.w700),
    titleSmall: archivo(14, FontWeight.w700),
    bodyLarge: archivo(16, FontWeight.w400, height: 1.45),
    bodyMedium: archivo(14, FontWeight.w400, height: 1.45),
    bodySmall: archivo(12.5, FontWeight.w500, height: 1.35),
    labelLarge: archivo(15, FontWeight.w700),
    labelMedium: archivo(12.5, FontWeight.w600),
    labelSmall: archivo(11, FontWeight.w700, width: 92, letterSpacing: 0.2),
  ).apply(bodyColor: ink, displayColor: ink);

  const pill = StadiumBorder();
  final hairline = BorderSide(color: plates.hairline);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [plates],
    fontFamily: 'Archivo',
    textTheme: text,
    scaffoldBackgroundColor: ground,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: ground,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: hairline,
      ),
    ),
    dividerTheme: DividerThemeData(color: plates.hairline, thickness: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        shape: pill,
        textStyle: text.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        disabledBackgroundColor: scheme.surfaceContainerHighest,
        disabledForegroundColor: muted,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 56),
        shape: pill,
        foregroundColor: ink,
        side: BorderSide(color: scheme.outline),
        textStyle: text.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: 22),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: pill,
        foregroundColor: ink,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    chipTheme: ChipThemeData(
      shape: pill,
      side: hairline,
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: ink,
      checkmarkColor: ground,
      labelStyle: text.labelLarge?.copyWith(fontSize: 14, color: ink),
      secondaryLabelStyle: text.labelLarge?.copyWith(
        fontSize: 14,
        color: ground,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      showCheckmark: false,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(0, 52),
        foregroundColor: ink,
        selectedBackgroundColor: ink,
        selectedForegroundColor: ground,
        side: BorderSide(color: scheme.outline),
        textStyle: text.labelLarge?.copyWith(fontSize: 14),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? brandGreen : null,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? plates.onGreen : null,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? brandGreen : null,
      ),
      checkColor: WidgetStatePropertyAll(plates.onGreen),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: ink, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: plates.redInk),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: plates.redInk, width: 2),
      ),
      labelStyle: text.bodyLarge?.copyWith(color: muted),
      floatingLabelStyle: text.bodyMedium?.copyWith(
        color: ink,
        fontWeight: FontWeight.w600,
      ),
      helperStyle: text.bodySmall?.copyWith(color: muted),
      errorStyle: text.bodySmall?.copyWith(color: plates.redInk),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      indicatorColor: brandGreen,
      indicatorShape: pill,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected) ? plates.onGreen : muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => text.labelMedium?.copyWith(
          color: s.contains(WidgetState.selected) ? ink : muted,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w600,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: brandGreen,
      indicatorShape: pill,
      selectedIconTheme: IconThemeData(color: plates.onGreen),
      unselectedIconTheme: IconThemeData(color: muted),
      selectedLabelTextStyle: text.labelMedium?.copyWith(color: ink),
      unselectedLabelTextStyle: text.labelMedium?.copyWith(color: muted),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: scheme.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: text.titleLarge,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: text.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
        fontWeight: FontWeight.w600,
      ),
      actionTextColor: brandGreen,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 12,
      titleTextStyle: text.titleSmall?.copyWith(fontSize: 15, color: ink),
      subtitleTextStyle: text.bodySmall?.copyWith(color: muted),
      iconColor: ink,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: ink,
      circularTrackColor: Colors.transparent,
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const _BackGlyph(),
    ),
  );
}

class _BackGlyph extends StatelessWidget {
  const _BackGlyph();
  @override
  Widget build(BuildContext context) => Glyph(DorakGlyph.arrowLeft);
}

/// Renders a [DorakGlyph] in the ambient icon color, like [Icon].
class Glyph extends StatelessWidget {
  const Glyph(this.glyph, {super.key, this.size, this.color, this.label});

  final DorakGlyph glyph;
  final double? size;
  final Color? color;

  /// Accessible name; leave null when text beside the glyph says the same.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final icon = IconTheme.of(context);
    final s = size ?? icon.size ?? 24;
    final c = color ?? icon.color ?? Theme.of(context).colorScheme.onSurface;
    final picture = SvgPicture.string(
      glyph.svg,
      width: s,
      height: s,
      colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
    );
    return label == null
        ? ExcludeSemantics(child: picture)
        : Semantics(label: label, image: true, child: picture);
  }
}
