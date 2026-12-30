// Note: On Flutter <3.47, replace package:material_ui/material_ui.dart with package:flutter/material.dart.
import 'package:material_ui/material_ui.dart';

/// 3Blue1Brown-inspired color palette for ManimPocket.
abstract final class ManimPalette {
  static const Color bgDeep = Color(0xFF0D1117);
  static const Color bgCard = Color(0xFF161B22);
  static const Color bgElevated = Color(0xFF1F2630);
  static const Color border = Color(0xFF30363D);

  static const Color cyan = Color(0xFF58C4DD); // Primary 3Blue1Brown accent
  static const Color gold = Color(0xFFF7D046); // Formulas & strings
  static const Color emerald = Color(0xFF83C167); // Voiceover & success
  static const Color coral = Color(0xFFFF6B6B); // Mic recording & errors

  static const Color textPrimary = Color(0xFFE6EDF3);
  static const Color textMuted = Color(0xFF8B949E);
}

/// Application dark theme tuned for one-handed mobile coding and EdTech readability.
abstract final class ManimTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: ManimPalette.cyan,
      onPrimary: ManimPalette.bgDeep,
      secondary: ManimPalette.gold,
      onSecondary: ManimPalette.bgDeep,
      tertiary: ManimPalette.emerald,
      error: ManimPalette.coral,
      surface: ManimPalette.bgCard,
      onSurface: ManimPalette.textPrimary,
      onSurfaceVariant: ManimPalette.textMuted,
      outline: ManimPalette.border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ManimPalette.bgDeep,
      cardColor: ManimPalette.bgCard,
      dividerColor: ManimPalette.border,
      appBarTheme: const AppBarTheme(
        backgroundColor: ManimPalette.bgCard,
        foregroundColor: ManimPalette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: ManimPalette.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: ManimPalette.bgCard,
        indicatorColor: ManimPalette.cyan.withValues(alpha: 0.18),
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? ManimPalette.cyan : ManimPalette.textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: isSelected ? ManimPalette.cyan : ManimPalette.textMuted,
          );
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: ManimPalette.cyan,
        inactiveTrackColor: ManimPalette.border,
        thumbColor: ManimPalette.cyan,
        overlayColor: ManimPalette.cyan.withValues(alpha: 0.18),
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ManimPalette.bgDeep,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ManimPalette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ManimPalette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ManimPalette.cyan, width: 1.4),
        ),
        hintStyle: const TextStyle(color: ManimPalette.textMuted, fontSize: 13),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ManimPalette.bgCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: ManimPalette.bgElevated,
        contentTextStyle: TextStyle(color: ManimPalette.textPrimary),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
