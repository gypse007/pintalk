import 'package:flutter/material.dart';

/// Official PinTalk Design System tokens (`pintalk_design_system.md`).
///
/// Tactile Modern Utility: warm sunlit cream canvas, Forest Teal primary for
/// spatial/location trust, Burnt Terracotta secondary for active voice & PTT,
/// deep charcoal-slate Mini Call Bar, and crisp tonal surface steps.
class AppColors {
  // Brand & semantic accents
  static const green = Color(0xFF0E6B5B); // Primary — Forest Teal
  static const greenDark = Color(0xFF005144);
  static const greenSoft = Color(0xFFDCECE8); // teal-tint
  static const onGreenSoft = Color(0xFF0A4D41);

  static const orange = Color(0xFFB32B00); // Secondary — Burnt Terracotta
  static const orangeDark = Color(0xFF8C1810);
  static const orangeBright = Color(0xFFFD5F35);
  static const terracottaHalo = Color(0xFFF3D5CB);
  static const onTerracottaHalo = Color(0xFF6E1A00);

  static const amberSoft = Color(0xFFF4ECD6); // amber-tint
  static const amberInk = Color(0xFF573E00);
  static const sosTint = Color(0xFFF9E3DB);
  static const onSosTint = Color(0xFF8C1810);
  static const avatarIndigo = Color(0xFF2E4374);

  // Persistent call bar
  static const callBar = Color(0xFF19201D);
  static const callBarMuted = Color(0xFFA9B3AE);

  // Warm cream & stone tonal surfaces (light mode outdoor daylight)
  static const cream = Color(0xFFFBF9F3); // background / surface
  static const surfaceLowest = Color(0xFFFFFFFF);
  static const surfaceLow = Color(0xFFF5F3EE);
  static const sand = Color(0xFFF0EEE8); // surface-container
  static const surfaceHigh = Color(0xFFEAE8E2);
  static const surfaceHighest = Color(0xFFE4E2DD);

  // Ink & outlines
  static const ink = Color(0xFF1B1C19); // on-surface
  static const muted = Color(0xFF3F4946); // on-surface-variant
  static const outline = Color(0xFF6F7975);
  static const border = Color(0xFFBEC9C4); // outline-variant
}

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.cream,
    colorScheme: const ColorScheme.light(
      primary: AppColors.green,
      onPrimary: Colors.white,
      primaryContainer: AppColors.greenDark,
      onPrimaryContainer: Color(0xFFB7FFEC),
      secondary: AppColors.orange,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.orangeBright,
      onSecondaryContainer: Color(0xFF3C0800),
      error: Color(0xFFBA1A1A),
      onError: Colors.white,
      surface: AppColors.cream,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.muted,
      outline: AppColors.outline,
      outlineVariant: AppColors.border,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.cream,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.callBar,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.green, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
  );
}
