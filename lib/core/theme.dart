import 'package:flutter/material.dart';

/// Dallal brand colors (see DESIGN.md).
abstract final class DallalColors {
  static const clay = Color(0xFFB5502F); // Najran pottery
  static const palm = Color(0xFF1F5F4A); // palm green
  static const sand = Color(0xFFF4E9D8); // sand
}

ThemeData buildDallalTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: DallalColors.clay,
    primary: DallalColors.clay,
    secondary: DallalColors.palm,
    surface: Colors.white,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFFBF7F1),
    appBarTheme: const AppBarTheme(
      backgroundColor: DallalColors.clay,
      foregroundColor: Colors.white,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
