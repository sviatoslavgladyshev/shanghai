import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/widgets/buttons/toggle.dart';

class ThemeModeService {
  static const String _storageKey = 'theme_mode';
  static final ValueNotifier<AppThemeMode> _modeNotifier =
      ValueNotifier<AppThemeMode>(AppThemeMode.system);

  static bool _initialized = false;

  static ValueListenable<AppThemeMode> get modeListenable => _modeNotifier;
  static AppThemeMode get mode => _modeNotifier.value;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      _modeNotifier.value = _fromStorage(raw);
    } catch (_) {
      _modeNotifier.value = AppThemeMode.system;
    }
  }

  static Future<void> setMode(AppThemeMode mode) async {
    if (_modeNotifier.value != mode) {
      _modeNotifier.value = mode;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, _toStorage(mode));
    } catch (_) {
      // Keep current in-memory mode even if persistence fails.
    }
  }

  static AppThemeMode _fromStorage(String? raw) {
    switch (raw) {
      case 'light':
        return AppThemeMode.light;
      case 'dark':
        return AppThemeMode.dark;
      case 'system':
      default:
        return AppThemeMode.system;
    }
  }

  static String _toStorage(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.light:
        return 'light';
      case AppThemeMode.dark:
        return 'dark';
      case AppThemeMode.system:
        return 'system';
    }
  }
}
