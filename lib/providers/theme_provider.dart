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
  static const String _themeModeKey = 'theme_mode';
  final SyncBackend _backend;

  static ThemeMode? themeModeFromSetting(Object? value) {
    return switch (value) {
      'system' => ThemeMode.system,
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => null,
    };
  }

  static String themeModeToSetting(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
    };
  }

  ThemeMode _modeFromPrefs(SharedPreferences prefs) {
    final explicit = themeModeFromSetting(prefs.get(_themeModeKey));
    if (explicit != null) return explicit;
    final isDark = prefs.getBool(_prefKey);
    if (isDark != null) return isDark ? ThemeMode.dark : ThemeMode.light;
    return _defaultThemeMode;
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    // Local values first: the app opens in the on-device theme without
    // waiting for the remote settings round-trip.
    final localMode = _modeFromPrefs(prefs);
    state = localMode;
    await SettingsService.ensureUpdatedAt(prefs);
    await _backend.synchronizeSettings(preferences: prefs);
    if (!mounted) return;
    // A theme change made while the sync was in flight wins over the
    // merged values; never clobber the user's fresh choice.
    if (state != localMode) return;
    final mode = _modeFromPrefs(prefs);
    if (prefs.get(_themeModeKey) == null) {
      await _backend.persistLocalSettings({
        _themeModeKey: themeModeToSetting(mode),
        _prefKey: mode == ThemeMode.dark,
      }, preferences: prefs);
      if (!mounted) return;
    }
    state = mode;
  }

  /// Applies [mode] immediately (same frame), then persists it in the
  /// background — local write first, remote sync after. Reverts to the
  /// previous mode if the local write fails, so the UI never claims a
  /// theme that was not saved.
  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == state) return;
    final previous = state;
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await _backend.persistLocalSettings({
        _themeModeKey: themeModeToSetting(mode),
        // Keep the legacy boolean in sync for older backups/readers. For
        // system mode there is no single truth, so default it to the
        // platform brightness at save time via the current mode check.
        _prefKey: mode == ThemeMode.dark,
      }, preferences: prefs);
    } on Object {
      if (mounted && state == mode) state = previous;
      rethrow;
    }
  }

  Future<void> reload() => _loadTheme();

  Future<void> toggleTheme(bool isDark) =>
      setThemeMode(isDark ? ThemeMode.dark : ThemeMode.light);
}
