import 'package:flutter/material.dart';

import 'models/machine.dart';

const brandGreen = Color(0xFF7CB701);
const brandGray = Color(0xFF98999B);
const brandBlack = Color(0xFF000000);
const brandWhite = Color(0xFFFFFFFF);

Color statusColor(BuildContext context, MachineStatus s) => switch (s) {
  MachineStatus.free => brandGreen,
  MachineStatus.busy => brandGray,
  MachineStatus.queued => Theme.of(context).colorScheme.onSurface,
};

String statusLabel(MachineStatus s) => switch (s) {
  MachineStatus.free => 'Free',
  MachineStatus.busy => 'Busy',
  MachineStatus.queued => 'Queue',
};

IconData statusIcon(MachineStatus s) => switch (s) {
  MachineStatus.free => Icons.check_circle,
  MachineStatus.busy => Icons.timelapse,
  MachineStatus.queued => Icons.groups,
};

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: brandGreen,
        brightness: brightness,
      ).copyWith(
        primary: brandGreen,
        onPrimary: brandBlack,
        surface: dark ? const Color(0xFF0E0F0E) : brandWhite,
        onSurfaceVariant: dark
            ? const Color(0xFFB4B5B7)
            : const Color(0xFF5F6062),
        outlineVariant: dark
            ? const Color(0xFF2A2B2A)
            : const Color(0xFFE3E4E5),
        secondary: brandGreen,
        onSecondary: brandBlack,
        secondaryContainer: brandGreen.withValues(alpha: 0.25),
        onSecondaryContainer: dark ? brandWhite : brandBlack,
        tertiary: brandGray,
        error: dark ? brandWhite : brandBlack,
        onError: dark ? brandBlack : brandWhite,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: Typography.material2021(platform: TargetPlatform.android)
        .englishLike
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
        .copyWith(
          headlineMedium: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
          titleLarge: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Color.alphaBlend(
        brandGreen.withValues(alpha: dark ? 0.10 : 0.08),
        scheme.surface,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: brandGreen.withValues(alpha: 0.25),
    ),
    navigationRailTheme: NavigationRailThemeData(
      indicatorColor: brandGreen.withValues(alpha: 0.25),
    ),
  );
}
