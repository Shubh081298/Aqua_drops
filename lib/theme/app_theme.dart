import 'package:flutter/material.dart';

/// Material themes. The app's own colours come from [AppColors]; these make
/// the built-in widgets (dialogs, sheets, text fields, switches, app bars)
/// match, so nothing falls back to a light default in dark mode.
abstract final class AppTheme {
  static const _bg      = Color(0xFF0A111A);
  static const _card    = Color(0xFF131D2A);
  static const _subtle  = Color(0xFF182435);
  static const _raised  = Color(0xFF1D2B3D);
  static const _border  = Color(0xFF243447);
  static const _text    = Color(0xFFE6EDF5);
  static const _accent  = Color(0xFF3A86D1);

  static ThemeData light() => ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF102D4A)),
        useMaterial3: true,
        fontFamily: 'Roboto',
      );

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _accent,
      brightness: Brightness.dark,
    ).copyWith(
      primary: _accent,
      onPrimary: Colors.white,
      surface: _card,
      onSurface: _text,
      onSurfaceVariant: const Color(0xFF9AAEC3),
      outline: _border,
      outlineVariant: _border,
      surfaceContainerLowest: _bg,
      surfaceContainerLow: _card,
      surfaceContainer: _subtle,
      surfaceContainerHigh: _raised,
      surfaceContainerHighest: _raised,
      surfaceTint: Colors.transparent,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: _bg,
      canvasColor: _card,
      dividerColor: _border,
      appBarTheme: const AppBarTheme(
        backgroundColor: _card,
        foregroundColor: _text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: _card,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: _accent.withValues(alpha: 0.22),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: _raised,
        contentTextStyle: TextStyle(color: _text),
      ),
    );
  }
}
