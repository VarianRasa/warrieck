import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/backend_service.dart';
import '../services/settings_service.dart';
import '../services/sync_backend.dart';

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((
  ref,
) {
  return ThemeModeNotifier(ref.read(syncBackendProvider));
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(this._backend) : super(_defaultThemeMode) {
    _loadTheme();
  }

  static const bool defaultIsDark = true;
  static const ThemeMode _defaultThemeMode = defaultIsDark
      ? ThemeMode.dark
      : ThemeMode.light;
  static const String _prefKey = 'dark_mode';
  final SyncBackend _backend;

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    await SettingsService.ensureUpdatedAt(prefs);
    await _backend.synchronizeSettings(preferences: prefs);
    final isDark = prefs.getBool(_prefKey) ?? defaultIsDark;
    if (prefs.getBool(_prefKey) == null) {
      await _backend.persistLocalSettings({
        _prefKey: isDark,
      }, preferences: prefs);
    }
    state = isDark ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> toggleTheme(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await _backend.persistLocalSettings({_prefKey: isDark}, preferences: prefs);
    state = isDark ? ThemeMode.dark : ThemeMode.light;
  }
}
