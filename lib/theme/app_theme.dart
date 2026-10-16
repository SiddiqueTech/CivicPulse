import 'package:flutter/material.dart';

class AppTheme {
  static const Color deepTeal = Color(0xFF00383B);
  static const Color teal = Color(0xFF06494D);
  static const Color tealLight = Color(0xFF1D555A);
  static const Color paleMint = Color(0xFFEAF3F2);
  static const Color paleMint2 = Color(0xFFDCEBE9);
  static const Color ink = Color(0xFF18383B);
  static const Color muted = Color(0xFF75888A);
  static const Color page = Color(0xFFF8FAFA);
  static const Color border = Color(0xFFD6E1E1);
  static const Color orange = Color(0xFFE49A37);
  static const Color green = Color(0xFF229B70);
  static const Color red = Color(0xFFD85C5C);

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: page,
    colorScheme: ColorScheme.fromSeed(
      seedColor: teal,
      primary: deepTeal,
      secondary: tealLight,
      surface: Colors.white,
    ),
    fontFamily: 'Roboto',
    appBarTheme: const AppBarTheme(
      backgroundColor: deepTeal,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      hintStyle: const TextStyle(color: muted, fontSize: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: teal, width: 1.4),
      ),
    ),
  );
}
