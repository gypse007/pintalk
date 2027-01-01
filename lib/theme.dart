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
  static const greenBorder = Color(0xFFB4D8D0);
  static const onGreenSoft = Color(0xFF0A4D41);

  static const orange = Color(0xFFB32B00); // Secondary — Burnt Terracotta
  static const orangeDark = Color(0xFF8C1810);
  static const orangeBright = Color(0xFFFD5F35);
  static const terracottaHalo = Color(0xFFF3D5CB);
  static const onTerracottaHalo = Color(0xFF6E1A00);

  static const amber = Color(0xFFD97706);
  static const amberSoft = Color(0xFFF4ECD6); // amber-tint
  static const amberInk = Color(0xFF573E00);
  static const sosTint = Color(0xFFF9E3DB);
  static const onSosTint = Color(0xFF8C1810);
  static const avatarIndigo = Color(0xFF2E4374);

  // Persistent call bar / dark cockpit HUD
  static const callBar = Color(0xFF19201D);
  static const callBarSurface = Color(0xFF242E2A);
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

/// Consistent spacing scale (4 dp base grid).
class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;
  static const double minTap = 48;
}

/// Consistent corner radii.
class AppRadii {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double pill = 999;
}

/// Shared motion timings following the UI plan:
/// - 100 ms for presses
/// - 200–300 ms for transitions
/// - Always respect reduced motion via `MediaQuery.maybeDisableAnimationsOf`.
class AppMotion {
  static const Duration press = Duration(milliseconds: 100);
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration normal = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 300);

  static const Curve spring = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve easeOut = Curves.easeOutCubic;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration adapt(BuildContext context, Duration base) =>
      reduced(context) ? Duration.zero : base;
}

/// Pre-rendered transparent 3D isometric asset paths.
/// Single camera angle, light direction, and palette across all icons.
/// Used for ecosystem cards, onboarding, and empty states (never on working map).
class AppIso {
  static const String core = 'assets/iso/core.png';
  static const String ops = 'assets/iso/ops.png';
  static const String cycle = 'assets/iso/cycle.png';
  static const String moto = 'assets/iso/moto.png';
  static const String trek = 'assets/iso/trek.png';
  static const String digipin = 'assets/iso/digipin.png';
  static const String safezone = 'assets/iso/safezone.png';
  static const String battery = 'assets/iso/battery.png';
}

/// Tabular numeral helper for distances, speeds, timers, GPS accuracy & DIGIPIN.
TextStyle tabularStyle(TextStyle base) => base.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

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
        minimumSize: const Size(AppSpacing.minTap, AppSpacing.minTap),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        minimumSize: const Size(AppSpacing.minTap, AppSpacing.minTap),
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  );
}
