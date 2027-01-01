import 'package:flutter/material.dart';

/// Motorsport-inspired color palette and theme helpers.
class AppTheme {
  static const Color bgDark = Color(0xFF14181F);
  static const Color surface = Color(0xFF1E242E);
  static const Color surfaceRaised = Color(0xFF28303D);
  static const Color border = Color(0xFF364152);
  static const Color accentRed = Color(0xFFE53935);
  static const Color accentAmber = Color(0xFFF59E0B);
  static const Color accentEmerald = Color(0xFF10B981);
  static const Color accentSky = Color(0xFF38BDF8);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);

  static ThemeData darkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      colorScheme: const ColorScheme.dark(
        primary: accentRed,
        secondary: accentAmber,
        surface: surface,
        onPrimary: Colors.white,
        onSecondary: Color(0xFF14181F),
        onSurface: textPrimary,
      ),
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
    );
  }
}
