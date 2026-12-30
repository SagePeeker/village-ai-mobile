import 'package:flutter/material.dart';

class VillageColors {
  // Minimalist Jarvis obsidian & arc-cyan palette
  static const bg = Color(0xFF060A10);
  static const surface = Color(0xFF0C121B);
  static const surfaceAlt = Color(0xFF121C29);
  static const border = Color(0xFF1B2A3D);
  static const borderBright = Color(0xFF28425E);
  static const text = Color(0xFFEAF2F8);
  static const muted = Color(0xFF7D93AC);

  static const tool = Color(0xFF10B981);   // Nominal emerald
  static const cache = Color(0xFF06B6D4);  // Ice cyan memory
  static const fast = Color(0xFF22D3EE);   // Arc-reactor cyan
  static const smart = Color(0xFFF59E0B);  // Precision amber
  static const wheel = Color(0xFFA78BFA);  // Relay violet
  static const danger = Color(0xFFF43F5E); // Critical coral
}

class VillageType {
  static const TextStyle mono = TextStyle(
    fontFamily: 'monospace',
    fontFeatures: [FontFeature.tabularFigures()],
    color: VillageColors.text,
  );

  static const TextStyle hudLabel = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.3,
    color: VillageColors.muted,
  );
}

ThemeData buildVillageDarkTheme() {
  const scheme = ColorScheme.dark(
    surface: VillageColors.surface,
    primary: VillageColors.fast,
    secondary: VillageColors.tool,
    error: VillageColors.danger,
    onSurface: VillageColors.text,
    onPrimary: Color(0xFF021116),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: VillageColors.bg,
    dividerColor: VillageColors.border,
    appBarTheme: const AppBarTheme(
      backgroundColor: VillageColors.bg,
      foregroundColor: VillageColors.text,
      elevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: VillageColors.text,
      ),
    ),
    cardTheme: CardThemeData(
      color: VillageColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: VillageColors.border),
      ),
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 66,
      backgroundColor: VillageColors.bg,
      surfaceTintColor: Colors.transparent,
      indicatorColor: VillageColors.fast.withValues(alpha: 0.14),
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: VillageColors.fast.withValues(alpha: 0.30)),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final active = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 11,
          letterSpacing: 0.4,
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          color: active ? VillageColors.fast : VillageColors.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final active = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 21,
          color: active ? VillageColors.fast : VillageColors.muted,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: VillageColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: VillageColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: VillageColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: VillageColors.fast.withValues(alpha: 0.75), width: 1.25),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: VillageColors.surfaceAlt,
      contentTextStyle: const TextStyle(color: VillageColors.text, fontSize: 13),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: VillageColors.borderBright),
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
