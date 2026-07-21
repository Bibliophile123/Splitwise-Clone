import 'package:flutter/cupertino.dart';

/// App-wide theming for SplitBot.
///
/// Design language: Cupertino-first (iOS-native look and feel on both
/// platforms). See frontend/DESIGN.md for the full rationale and rules.
abstract final class AppTheme {
  /// Brand tint used as the Cupertino primary color.
  static const Color primary = CupertinoColors.activeGreen;

  static const barColor = CupertinoDynamicColor.withBrightness(
    color: Color(0xCCF9F9F9), // Translucent light
    darkColor: Color(0xB31D1D1D), // Translucent dark
  );

  static const CupertinoThemeData adaptive = CupertinoThemeData(
    primaryColor: primary,
    barBackgroundColor: barColor,
  );

  static const CupertinoThemeData light = CupertinoThemeData(
    brightness: Brightness.light,
    primaryColor: primary,
    barBackgroundColor: Color(0xCCF9F9F9),
  );

  static const CupertinoThemeData dark = CupertinoThemeData(
    brightness: Brightness.dark,
    primaryColor: primary,
    barBackgroundColor: Color(0xB31D1D1D),
  );
}

/// Semantic color tokens for glassmorphism and premium UI elements.
///
/// Use these instead of raw hex values anywhere the design calls for
/// glass surfaces, gradient accents, or balance colours.
abstract final class AppColors {
  // ── Glass surface ──────────────────────────────────────────────────────────
  static const Color glassLight = Color(0xBEFFFFFF);
  static const Color glassDark = Color(0xB01C1C1E);

  static const Color glassBorderLight = Color(0x80FFFFFF);
  static const Color glassBorderDark = Color(0x22FFFFFF);

  static const Color glassShimmerLight = Color(0x50FFFFFF);
  static const Color glassShimmerDark = Color(0x12FFFFFF);

  // ── Brand gradient stops (welcome screen) ──────────────────────────────────
  static const Color gradGreen = Color(0xFF34C759);
  static const Color gradTeal = Color(0xFF32ADE6);
  static const Color gradBlue = Color(0xFF007AFF);

  // ── Semantic balance colors (always vivid — not adaptive) ──────────────────
  static const Color positive = Color(0xFF30D158); // owes you
  static const Color negative = Color(0xFFFF453A); // you owe

  // ── Page gradient backgrounds ──────────────────────────────────────────────
  static const List<Color> darkPageGradient = [
    Color(0xFF000000),
    Color(0xFF0D1A15),
    Color(0xFF091420),
  ];

  static const List<Color> lightPageGradient = [
    Color(0xFFF2F2F7),
    Color(0xFFE8F5EE),
    Color(0xFFEBF3FA),
  ];

  /// Adaptive glass surface color.
  static Color glass(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? glassDark
        : glassLight;
  }

  /// Adaptive glass border color.
  static Color glassBorder(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? glassBorderDark
        : glassBorderLight;
  }

  /// Adaptive glass shimmer (top-left gradient highlight).
  static Color glassShimmer(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? glassShimmerDark
        : glassShimmerLight;
  }

  /// Adaptive page gradient stops.
  static List<Color> pageGradient(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? darkPageGradient
        : lightPageGradient;
  }
}
