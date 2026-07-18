import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Odyssey design tokens — the "Copilot dark" language from the Turn 3 mock.
/// Colours are used exactly as specified in the design canvas.
class AppTokens {
  // Surfaces
  static const surface = Color(0xFF111318);
  static const surfaceContainerLow = Color(0xFF191C20);
  static const surfaceContainer = Color(0xFF1D2024);
  static const surfaceContainerHigh = Color(0xFF282A2F);

  // Content
  static const onSurface = Color(0xFFE3E2E9);
  static const onSurfaceVariant = Color(0xFFC4C6CF);
  static const outline = Color(0xFF8E9099);
  static const outlineVariant = Color(0xFF43474E);

  // Primary
  static const primary = Color(0xFFAAC7FF);
  static const onPrimary = Color(0xFF0A305F);
  static const primaryContainer = Color(0xFF284777);
  static const onPrimaryContainer = Color(0xFFD7E2FF);

  // Secondary / tertiary
  static const secondaryContainer = Color(0xFF3E4759);
  static const onSecondaryContainer = Color(0xFFDAE2F9);
  static const tertiaryContainer = Color(0xFF573E5C);
  static const onTertiaryContainer = Color(0xFFFBD7FC);

  // Semantic
  static const warn = Color(0xFFFFB77C);
  static const positive = Color(0xFF7EE0A8);

  /// The AI / Gemma gradient — used ONLY for AI elements.
  static const LinearGradient aiGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFAAC7FF), Color(0xFFC6C0FF), Color(0xFFE7B9E6)],
    stops: [0.0, 0.5, 1.0],
  );

  // Radii
  static const rCard = 28.0;
  static const rTile = 20.0;
  static const rChip = 18.0;

  static ThemeData theme() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondary: onSecondaryContainer,
      onSecondary: Color(0xFF0F1B2E),
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: onSecondaryContainer,
      tertiary: onTertiaryContainer,
      onTertiary: Color(0xFF3A2540),
      tertiaryContainer: tertiaryContainer,
      onTertiaryContainer: onTertiaryContainer,
      error: warn,
      onError: Color(0xFF3A1B00),
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant,
      surfaceContainerLowest: Color(0xFF0C0E12),
      surfaceContainerLow: surfaceContainerLow,
      surfaceContainer: surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh,
      surfaceContainerHighest: Color(0xFF33353A),
      outline: outline,
      outlineVariant: outlineVariant,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      splashFactory: InkRipple.splashFactory,
    );

    final textTheme = GoogleFonts.manropeTextTheme(base.textTheme).apply(
      bodyColor: onSurface,
      displayColor: onSurface,
    );

    return base.copyWith(
      textTheme: textTheme,
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceContainerLow,
        indicatorColor: secondaryContainer,
        indicatorShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15)),
        elevation: 0,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
              color: selected ? onSecondaryContainer : onSurfaceVariant,
              size: 24);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.manrope(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? onSurface : onSurfaceVariant);
        }),
      ),
      dividerColor: outlineVariant,
    );
  }

  /// Sora heading style helper.
  static TextStyle sora(
          {double size = 16,
          FontWeight weight = FontWeight.w700,
          Color color = onSurface,
          double? letterSpacing,
          double? height}) =>
      GoogleFonts.sora(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
      );

  /// Manrope body style helper.
  static TextStyle manrope(
          {double size = 14,
          FontWeight weight = FontWeight.w500,
          Color color = onSurface,
          double? height}) =>
      GoogleFonts.manrope(
          fontSize: size, fontWeight: weight, color: color, height: height);
}
