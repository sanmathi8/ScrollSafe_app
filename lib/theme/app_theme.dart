import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Dark Colors
  static const Color background = Color(0xFF0D0E15);
  static const Color primary = Color(0xFF00E5FF);
  static const Color secondary = Color(0xFFFF0055);
  static const Color warning = Color(0xFFFFC107);
  static const Color cardColor = Color(0xFF161824);
  static const Color surfaceColor = Color(0xFF1A1D2B);

  // Light Colors
  static const Color backgroundLight = Color(0xFFF8F9FE);
  static const Color cardColorLight = Color(0xFFFFFFFF);
  static const Color surfaceColorLight = Color(0xFFF1F4F9);
  static const Color textPrimaryLight = Color(0xFF1A1D2B);
  static const Color textSecondaryLight = Color(0xFF535D7E);

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      primaryColor: primary,
      cardColor: cardColor,
      canvasColor: background,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        secondary: secondary,
        surface: surfaceColor,
        background: background,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: Colors.white),
        titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Colors.white),
        titleLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
        bodyLarge: TextStyle(fontSize: 16, color: Colors.white70),
        bodyMedium: TextStyle(fontSize: 14, color: Colors.white54),
      ),
      inputDecorationTheme: _inputTheme(isDark: true),
      elevatedButtonTheme: _buttonTheme(isDark: true),
    );
  }

  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: backgroundLight,
      primaryColor: primary,
      cardColor: cardColorLight,
      canvasColor: backgroundLight,
      colorScheme: const ColorScheme.light(
        primary: primary,
        secondary: secondary,
        surface: surfaceColorLight,
        background: backgroundLight,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: textPrimaryLight),
        titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textPrimaryLight),
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: textPrimaryLight),
        titleLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: textPrimaryLight),
        bodyLarge: TextStyle(fontSize: 16, color: textSecondaryLight),
        bodyMedium: TextStyle(fontSize: 14, color: textSecondaryLight),
      ),
      inputDecorationTheme: _inputTheme(isDark: false),
      elevatedButtonTheme: _buttonTheme(isDark: false),
    );
  }

  static InputDecorationTheme _inputTheme({required bool isDark}) {
    return InputDecorationTheme(
      filled: true,
      fillColor: isDark ? surfaceColor : surfaceColorLight,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.black12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: primary, width: 2),
      ),
      labelStyle: TextStyle(color: isDark ? Colors.white54 : textSecondaryLight),
      prefixIconColor: isDark ? Colors.white54 : textSecondaryLight,
    );
  }

  static ElevatedButtonThemeData _buttonTheme({required bool isDark}) {
    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.black,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 32),
        elevation: isDark ? 8 : 4,
        shadowColor: primary.withValues(alpha: 0.5),
      ),
    );
  }
}
