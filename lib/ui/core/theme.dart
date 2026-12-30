import 'package:flutter/material.dart';

class VillageColors {
  static const bg = Color(0xFF0A0D12);
  static const surface = Color(0xFF121720);
  static const surfaceAlt = Color(0xFF19212E);
  static const border = Color(0xFF253042);
  static const text = Color(0xFFF0F4F8);
  static const muted = Color(0xFF94A3B8);

  static const tool = Color(0xFF10B981);
  static const cache = Color(0xFF06B6D4);
  static const fast = Color(0xFF38BDF8);
  static const smart = Color(0xFFF59E0B);
  static const wheel = Color(0xFFA78BFA);
  static const danger = Color(0xFFF43F5E);
}

ThemeData buildVillageDarkTheme() {
  const scheme = ColorScheme.dark(
    surface: VillageColors.surface,
    primary: VillageColors.fast,
    secondary: VillageColors.tool,
    error: VillageColors.danger,
    onSurface: VillageColors.text,
    onPrimary: Color(0xFF04131C),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: VillageColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: VillageColors.surface,
      foregroundColor: VillageColors.text,
      elevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: VillageColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: VillageColors.border),
      ),
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: VillageColors.surface,
      indicatorColor: VillageColors.fast.withValues(alpha: 0.16),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final active = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          color: active ? VillageColors.text : VillageColors.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final active = states.contains(WidgetState.selected);
        return IconThemeData(
          color: active ? VillageColors.fast : VillageColors.muted,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: VillageColors.surfaceAlt,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: VillageColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: VillageColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: VillageColors.fast, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
  );
}
