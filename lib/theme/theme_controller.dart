import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the owner picked in Settings → Appearance.
enum AppThemeSetting { system, light, dark }

/// Light / Dark / System choice. Saved on this device only (not in Firebase).
class ThemeController extends ChangeNotifier {
  ThemeController._();
  static final ThemeController instance = ThemeController._();
  static const _key = 'theme_setting';

  AppThemeSetting _setting = AppThemeSetting.system;
  AppThemeSetting get setting => _setting;

  ThemeMode get mode => switch (_setting) {
        AppThemeSetting.light  => ThemeMode.light,
        AppThemeSetting.dark   => ThemeMode.dark,
        AppThemeSetting.system => ThemeMode.system,
      };

  /// True when the dark palette should be showing right now.
  bool get isDark => switch (_setting) {
        AppThemeSetting.dark   => true,
        AppThemeSetting.light  => false,
        AppThemeSetting.system =>
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
              Brightness.dark,
      };

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getString(_key);
      _setting = AppThemeSetting.values.firstWhere(
          (e) => e.name == v, orElse: () => AppThemeSetting.system);
    } catch (_) {
      _setting = AppThemeSetting.system;
    }
  }

  Future<void> set(AppThemeSetting s) async {
    if (s == _setting) return;
    _setting = s;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, s.name);
    } catch (_) {/* the choice still applies for this session */}
  }
}
