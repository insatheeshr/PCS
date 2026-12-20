import 'package:flutter/material.dart';

const Color pcsBlue = Color(0xFF185FA5);
const Color pcsLightBlue = Color(0xFFE6F1FB);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: pcsBlue, primary: pcsBlue);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFF5F8FC),
    appBarTheme: const AppBarTheme(
      backgroundColor: pcsBlue,
      foregroundColor: Colors.white,
      centerTitle: false,
    ),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: pcsBlue,
      foregroundColor: Colors.white,
    ),
  );
}
