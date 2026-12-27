import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single source of truth for the app-wide Light/Dark preference.
///
/// The selected mode is stored locally (never any personal data) and restored
/// before the first frame so there is no flash of the wrong theme on launch.
class ThemeController {
  ThemeController._();

  static const String storageKey = 'civic_pulse_theme_mode';
  static const String _darkValue = 'dark';
  static const String _lightValue = 'light';

  static final ValueNotifier<ThemeMode> mode = ValueNotifier<ThemeMode>(
    ThemeMode.light,
  );

  static bool _initialized = false;

  static bool get isDark => mode.value == ThemeMode.dark;

  /// Restores the saved preference. Safe to call more than once.
  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(storageKey);
      if (stored == _darkValue) {
        mode.value = ThemeMode.dark;
      } else if (stored == _lightValue) {
        mode.value = ThemeMode.light;
      }
    } catch (_) {
      // A missing platform store must never stop the app from launching.
      // The in-memory preference still works for the current session.
    }
  }

  /// Toggles between Light and Dark and persists the new choice.
  static Future<void> toggle() => setDark(!isDark);

  static Future<void> setDark(bool value) async {
    mode.value = value ? ThemeMode.dark : ThemeMode.light;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, value ? _darkValue : _lightValue);
    } catch (_) {
      // Persistence is best-effort; the live theme still changes immediately.
    }
  }

  /// Used by tests to start from a deterministic state.
  @visibleForTesting
  static void resetForTesting({ThemeMode value = ThemeMode.light}) {
    _initialized = false;
    mode.value = value;
  }
}
