import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const settingsUpdatedAtStorageKey = 'settings_updated_at';
const settingsUpdatedAtField = 'settingUpdatedAt';
const settingsDocumentUpdatedAtField = 'updatedAt';

const supportedSettingKeys = <String>[
  'dark_mode',
  'theme_mode',
  'reminder_enabled',
  'reminder_hour',
  'reminder_minute',
  'keep_screen_on',
  'sound_enabled',
  'vibration_enabled',
];

const supportedThemeModes = <String>['system', 'light', 'dark'];

class SettingsService {
  const SettingsService._();

  static bool isSupportedKey(String key) {
    return supportedSettingKeys.contains(key);
  }

  static bool isValidValue(String key, Object? value) {
    return switch (key) {
      'dark_mode' ||
      'reminder_enabled' ||
      'keep_screen_on' ||
      'sound_enabled' ||
      'vibration_enabled' => value is bool,
      'reminder_hour' => value is int && value >= 0 && value <= 23,
      'reminder_minute' => value is int && value >= 0 && value <= 59,
      'theme_mode' => value is String && supportedThemeModes.contains(value),
      _ => false,
    };
  }

  static void validate(Map<String, dynamic> values) {
    for (final entry in values.entries) {
      if (!isSupportedKey(entry.key)) {
        throw ArgumentError('Unsupported setting: ${entry.key}.');
      }
      if (!isValidValue(entry.key, entry.value)) {
        throw ArgumentError('Invalid value for setting: ${entry.key}.');
      }
    }
  }

  static Map<String, dynamic> readValues(SharedPreferences prefs) {
    final values = <String, dynamic>{};
    for (final key in supportedSettingKeys) {
      final value = prefs.get(key);
      if (value != null && isValidValue(key, value)) {
        values[key] = value;
      }
    }
    return values;
  }

  static Map<String, DateTime> readUpdatedAt(SharedPreferences prefs) {
    final encoded = prefs.getString(settingsUpdatedAtStorageKey);
    if (encoded == null) return <String, DateTime>{};

    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map) return <String, DateTime>{};
      final result = <String, DateTime>{};
      for (final entry in decoded.entries) {
        if (entry.key is! String || !isSupportedKey(entry.key as String)) {
          continue;
        }
        final value = entry.value;
        final parsed = value is String ? DateTime.tryParse(value) : null;
        if (parsed != null) {
          result[entry.key as String] = parsed.toUtc();
        }
      }
      return result;
    } on Object catch (_) {
      return <String, DateTime>{};
    }
  }

  static Future<void> ensureUpdatedAt(
    SharedPreferences prefs, {
    DateTime? at,
  }) async {
    final values = readValues(prefs);
    final timestamps = readUpdatedAt(prefs);
    final fallback = (at ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true))
        .toUtc();
    var changed = false;
    for (final key in values.keys) {
      if (!timestamps.containsKey(key)) {
        timestamps[key] = fallback;
        changed = true;
      }
    }
    if (changed) await _writeUpdatedAt(prefs, timestamps);
  }

  static Future<void> writeLocal(
    SharedPreferences prefs,
    Map<String, dynamic> values, {
    DateTime? updatedAt,
    Map<String, DateTime>? updatedAtByKey,
  }) async {
    validate(values);
    final timestamps = readUpdatedAt(prefs);
    final fallback = (updatedAt ?? DateTime.now()).toUtc();

    for (final entry in values.entries) {
      if (!await _setValue(prefs, entry.key, entry.value)) {
        throw StateError('Could not persist setting: ${entry.key}.');
      }
      timestamps[entry.key] = (updatedAtByKey?[entry.key] ?? fallback).toUtc();
    }
    await _writeUpdatedAt(prefs, timestamps);
  }

  static Future<void> removeLocal(
    SharedPreferences prefs,
    Iterable<String> keys,
  ) async {
    final timestamps = readUpdatedAt(prefs);
    for (final key in keys) {
      if (!isSupportedKey(key)) continue;
      await prefs.remove(key);
      timestamps.remove(key);
    }
    await _writeUpdatedAt(prefs, timestamps);
  }

  static Future<void> restoreUpdatedAt(
    SharedPreferences prefs,
    Map<String, DateTime> timestamps,
  ) async {
    await _writeUpdatedAt(prefs, timestamps);
  }

  static Future<void> _writeUpdatedAt(
    SharedPreferences prefs,
    Map<String, DateTime> timestamps,
  ) async {
    final encoded = <String, String>{
      for (final entry in timestamps.entries)
        if (isSupportedKey(entry.key))
          entry.key: entry.value.toUtc().toIso8601String(),
    };
    if (encoded.isEmpty) {
      await prefs.remove(settingsUpdatedAtStorageKey);
    } else {
      await prefs.setString(settingsUpdatedAtStorageKey, jsonEncode(encoded));
    }
  }

  static Future<bool> _setValue(
    SharedPreferences prefs,
    String key,
    Object value,
  ) {
    return switch (value) {
      bool value => prefs.setBool(key, value),
      int value => prefs.setInt(key, value),
      double value => prefs.setDouble(key, value),
      String value => prefs.setString(key, value),
      _ => Future<bool>.value(false),
    };
  }
}
