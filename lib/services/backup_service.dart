import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/saved_timer.dart';
import '../models/workout.dart';
import '../models/workout_history.dart';
import 'settings_service.dart';

/// Local keys intentionally included in a user backup. Firebase remains
/// separate because cloud reconciliation must not be triggered by a restore.
const workoutStorageKey = 'workouts';
const savedTimerStorageKey = 'saved_timers';
const historyStorageKey = 'workout_history';
const deletedWorkoutStorageKey = 'deleted_workouts';
const deletedSavedTimerStorageKey = 'deleted_saved_timers';
const deletedHistoryStorageKey = 'deleted_workout_history';
const favoriteWorkoutStorageKey = 'favorite_workout_ids';
const recentWorkoutStorageKey = 'recent_workout_ids';

const int backupVersion = 1;
const int maxBackupBytes = 5 * 1024 * 1024;
const backupSettingsKeys = supportedSettingKeys;
const _listKeys = <String>[
  workoutStorageKey,
  savedTimerStorageKey,
  historyStorageKey,
  deletedWorkoutStorageKey,
  deletedSavedTimerStorageKey,
  deletedHistoryStorageKey,
];

class BackupValidationException implements Exception {
  final String message;

  const BackupValidationException(this.message);

  @override
  String toString() => 'BackupValidationException: $message';
}

class BackupEnvelope {
  final int version;
  final DateTime exportedAt;
  final List<Map<String, dynamic>> workouts;
  final List<Map<String, dynamic>> savedTimers;
  final List<Map<String, dynamic>> history;
  final Map<String, dynamic> settings;
  final Map<String, List<String>> tombstones;
  final Map<String, dynamic> retention;

  const BackupEnvelope({
    required this.version,
    required this.exportedAt,
    required this.workouts,
    required this.savedTimers,
    required this.history,
    required this.settings,
    required this.tombstones,
    this.retention = const <String, dynamic>{},
  });

  Map<String, dynamic> toJson() {
    return {
      'format': 'warrieck-backup',
      'version': version,
      'exportedAt': exportedAt.toIso8601String(),
      'workouts': workouts,
      'savedTimers': savedTimers,
      'history': history,
      'settings': settings,
      'tombstones': tombstones,
      'retention': retention,
    };
  }

  String encode() => jsonEncode(toJson());

  factory BackupEnvelope.fromJson(Object? source) {
    if (source is! Map) {
      throw const BackupValidationException(
        'Backup root must be a JSON object.',
      );
    }
    final json = Map<String, dynamic>.from(source);
    if (json['format'] != 'warrieck-backup') {
      throw const BackupValidationException('Unsupported backup format.');
    }
    final version = json['version'];
    if (version != backupVersion) {
      throw BackupValidationException('Unsupported backup version: $version.');
    }
    final exportedAt = DateTime.tryParse(json['exportedAt']?.toString() ?? '');
    if (exportedAt == null) {
      throw const BackupValidationException('Backup exportedAt is invalid.');
    }

    return BackupEnvelope(
      version: version as int,
      exportedAt: exportedAt,
      workouts: _mapList(json['workouts'], 'workouts'),
      savedTimers: _mapList(json['savedTimers'], 'savedTimers'),
      history: _mapList(json['history'], 'history'),
      settings: _settingsMap(json['settings']),
      tombstones: _tombstoneMap(json['tombstones']),
      retention: _retentionMap(json['retention']),
    );
  }

  static List<Map<String, dynamic>> _mapList(Object? value, String name) {
    if (value is! List) {
      throw BackupValidationException('$name must be a JSON array.');
    }
    try {
      return value
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(growable: false);
    } catch (_) {
      throw BackupValidationException('$name contains an invalid record.');
    }
  }

  static Map<String, dynamic> _settingsMap(Object? value) {
    if (value == null) return <String, dynamic>{};
    if (value is! Map) {
      throw const BackupValidationException('settings must be a JSON object.');
    }
    final settings = Map<String, dynamic>.from(value);
    for (final key in settings.keys) {
      if (key == settingsUpdatedAtStorageKey) {
        final metadata = settings[key];
        if (metadata is! Map ||
            metadata.entries.any(
              (entry) =>
                  entry.key is! String ||
                  DateTime.tryParse(entry.value?.toString() ?? '') == null,
            )) {
          throw const BackupValidationException('Invalid settings metadata.');
        }
        continue;
      }
      if (!backupSettingsKeys.contains(key)) {
        throw BackupValidationException('Unsupported setting: $key.');
      }
      final setting = settings[key];
      // Delegates range checks (hour 0-23, minute 0-59, theme_mode values)
      // to the single source of truth in SettingsService.
      final valid = SettingsService.isValidValue(key, setting);
      if (!valid) {
        throw BackupValidationException('Invalid value for setting: $key.');
      }
    }
    return settings;
  }

  static Map<String, dynamic> _retentionMap(Object? value) {
    if (value == null) return <String, dynamic>{};
    if (value is! Map) {
      throw const BackupValidationException('retention must be an object.');
    }
    final result = <String, dynamic>{};
    for (final entry in value.entries) {
      if (entry.key != favoriteWorkoutStorageKey &&
          entry.key != recentWorkoutStorageKey) {
        throw BackupValidationException(
          'Unsupported retention field: ${entry.key}.',
        );
      }
      if (entry.value is! List ||
          (entry.value as List).any((item) => item is! String)) {
        throw const BackupValidationException('Retention IDs must be strings.');
      }
      result[entry.key as String] = (entry.value as List).cast<String>();
    }
    return result;
  }

  static Map<String, List<String>> _tombstoneMap(Object? value) {
    if (value == null) return <String, List<String>>{};
    if (value is! Map) {
      throw const BackupValidationException('tombstones must be an object.');
    }
    final result = <String, List<String>>{};
    const tombstoneKeys = <String>{
      deletedWorkoutStorageKey,
      deletedSavedTimerStorageKey,
      deletedHistoryStorageKey,
    };
    for (final entry in value.entries) {
      if (!tombstoneKeys.contains(entry.key) || entry.value is! List) {
        throw const BackupValidationException('Invalid tombstones.');
      }
      final ids = (entry.value as List).whereType<String>().toList();
      if (ids.length != (entry.value as List).length) {
        throw const BackupValidationException('Tombstone IDs must be strings.');
      }
      result[entry.key as String] = ids;
    }
    return result;
  }
}

class BackupService {
  const BackupService();

  /// Validates the complete backup before a caller asks the user to confirm
  /// replacing local data. No SharedPreferences values are changed here.
  BackupEnvelope validateJson(String encoded) {
    if (utf8.encode(encoded).length > maxBackupBytes) {
      throw const BackupValidationException(
        'Backup file is too large (maximum 5 MB).',
      );
    }
    final envelope = BackupEnvelope.fromJson(_decode(encoded));
    _validateRecordSchemas(envelope);
    if (utf8.encode(envelope.encode()).length > maxBackupBytes) {
      throw const BackupValidationException(
        'Backup file is too large (maximum 5 MB).',
      );
    }
    return envelope;
  }

  Future<String> exportJson({SharedPreferences? preferences}) async {
    final prefs = preferences ?? await SharedPreferences.getInstance();
    final envelope = BackupEnvelope(
      version: backupVersion,
      exportedAt: DateTime.now().toUtc(),
      workouts: _decodeRecords(prefs, workoutStorageKey),
      savedTimers: _decodeRecords(prefs, savedTimerStorageKey),
      history: _decodeRecords(prefs, historyStorageKey),
      settings: {
        for (final key in backupSettingsKeys)
          if (prefs.get(key) != null) key: prefs.get(key),
        if (prefs.getString(settingsUpdatedAtStorageKey) != null)
          settingsUpdatedAtStorageKey: jsonDecode(
            prefs.getString(settingsUpdatedAtStorageKey)!,
          ),
      },
      retention: {
        favoriteWorkoutStorageKey:
            prefs.getStringList(favoriteWorkoutStorageKey) ?? const <String>[],
        recentWorkoutStorageKey:
            prefs.getStringList(recentWorkoutStorageKey) ?? const <String>[],
      },
      tombstones: {
        for (final key in <String>[
          deletedWorkoutStorageKey,
          deletedSavedTimerStorageKey,
          deletedHistoryStorageKey,
        ])
          key: prefs.getStringList(key) ?? const <String>[],
      },
    );
    return envelope.encode();
  }

  Future<void> restoreJson(
    String encoded, {
    SharedPreferences? preferences,
  }) async {
    validateJson(encoded);
    final envelope = BackupEnvelope.fromJson(_decode(encoded));
    final prefs = preferences ?? await SharedPreferences.getInstance();
    final previous = <String, Object?>{
      for (final key in <String>[
        ..._listKeys,
        favoriteWorkoutStorageKey,
        recentWorkoutStorageKey,
        ...backupSettingsKeys,
        settingsUpdatedAtStorageKey,
      ])
        key: prefs.get(key),
    };

    try {
      await _writeRecords(prefs, workoutStorageKey, envelope.workouts);
      await _writeRecords(prefs, savedTimerStorageKey, envelope.savedTimers);
      await _writeRecords(prefs, historyStorageKey, envelope.history);
      await _writeTombstones(prefs, envelope.tombstones);
      await prefs.setStringList(
        favoriteWorkoutStorageKey,
        _retentionIds(envelope.retention[favoriteWorkoutStorageKey]),
      );
      await prefs.setStringList(
        recentWorkoutStorageKey,
        _retentionIds(envelope.retention[recentWorkoutStorageKey]),
      );
      for (final key in backupSettingsKeys) {
        final value = envelope.settings[key];
        if (value == null) {
          await prefs.remove(key);
        } else if (!await _setValue(prefs, key, value)) {
          throw BackupValidationException('Could not restore setting: $key.');
        }
      }
      final updatedAt = envelope.settings[settingsUpdatedAtStorageKey];
      if (updatedAt is Map) {
        await prefs.setString(
          settingsUpdatedAtStorageKey,
          jsonEncode(updatedAt),
        );
      } else {
        await prefs.remove(settingsUpdatedAtStorageKey);
      }
    } catch (error) {
      await _restorePrevious(prefs, previous);
      if (error is BackupValidationException) rethrow;
      throw BackupValidationException('Could not restore backup: $error');
    }
  }

  static List<String> _retentionIds(Object? value) {
    if (value is! List) return const <String>[];
    return value.whereType<String>().where((id) => id.isNotEmpty).toList();
  }

  static void _validateRecordSchemas(BackupEnvelope envelope) {
    _requireId(envelope.workouts, 'workouts');
    _requireId(envelope.savedTimers, 'savedTimers');
    _requireId(envelope.history, 'history');
    for (final record in envelope.workouts) {
      _validateWorkoutRecord(record);
    }
    for (final record in envelope.savedTimers) {
      _validateParses(
        () => SavedTimer.fromJson(record),
        'savedTimers',
        record['id'] as String,
      );
    }
    for (final record in envelope.history) {
      _validateHistoryRecord(record);
    }
    _validateRecordJson(envelope.workouts, 'workouts');
    _validateRecordJson(envelope.savedTimers, 'savedTimers');
    _validateRecordJson(envelope.history, 'history');
    _validateUniqueIds(envelope.workouts, 'workouts');
    _validateUniqueIds(envelope.savedTimers, 'savedTimers');
    _validateUniqueIds(envelope.history, 'history');
    _validateTombstoneIds(envelope);
    _validateRetentionIds(envelope);
  }

  /// Structural validation: the model `fromJson` factories are deliberately
  /// lenient (they fabricate defaults for missing fields), so a backup
  /// record with wrong-typed fields would parse "successfully" and then
  /// silently degrade at load time. Reject those records up front instead.
  static void _validateWorkoutRecord(Map<String, dynamic> record) {
    _requireStringFields(record, const [
      'name',
      'description',
      'type',
      'category',
      'iconName',
    ], 'workouts');
    _requireNumericFields(record, const [
      'duration',
      'rounds',
      'workTime',
      'restTime',
      'intervalTime',
      'transitionTime',
      'restBetweenExercise',
      'colorValue',
    ], 'workouts');
    final exercises = record['exercises'];
    if (exercises != null) {
      if (exercises is! List) {
        throw const BackupValidationException(
          'workouts.exercises must be a JSON array.',
        );
      }
      for (final entry in exercises) {
        if (entry is! Map) {
          throw const BackupValidationException(
            'workouts.exercises contains a non-object record.',
          );
        }
        final exercise = Map<String, dynamic>.from(entry);
        _requireStringFields(exercise, const [
          'id',
          'name',
          'description',
        ], 'workouts.exercises');
        _requireNumericFields(exercise, const [
          'reps',
          'sets',
          'duration',
        ], 'workouts.exercises');
        final isTimed = exercise['isTimed'];
        if (isTimed != null && isTimed is! bool) {
          throw const BackupValidationException(
            'workouts.exercises.isTimed must be a boolean.',
          );
        }
      }
    }
    _validateParses(
      () => Workout.fromJson(record),
      'workouts',
      record['id'] as String,
    );
  }

  static void _validateHistoryRecord(Map<String, dynamic> record) {
    _requireNumericFields(record, const ['duration', 'totalRounds'], 'history');
    _validateParses(
      () => WorkoutHistory.fromJson(record),
      'history',
      record['id'] as String,
    );
    // Round-trip through the model so history written by this app version
    // is guaranteed to be readable by it after a restore.
    final parsed = WorkoutHistory.fromJson(record);
    try {
      jsonEncode(parsed.toJson());
    } on Object catch (error) {
      throw BackupValidationException(
        'history record ${parsed.id} cannot be re-encoded: $error',
      );
    }
  }

  static void _validateParses(
    Object? Function() parse,
    String collection,
    String id,
  ) {
    try {
      parse();
    } on Object catch (error) {
      throw BackupValidationException(
        '$collection record $id is invalid: $error',
      );
    }
  }

  static void _requireStringFields(
    Map<String, dynamic> record,
    List<String> fields,
    String collection,
  ) {
    for (final field in fields) {
      final value = record[field];
      if (value != null && value is! String) {
        throw BackupValidationException('$collection.$field must be a string.');
      }
    }
  }

  static void _requireNumericFields(
    Map<String, dynamic> record,
    List<String> fields,
    String collection,
  ) {
    for (final field in fields) {
      final value = record[field];
      if (value == null) continue;
      final valid =
          value is int ||
          value is double ||
          (value is String && int.tryParse(value) != null);
      if (!valid) {
        throw BackupValidationException('$collection.$field must be a number.');
      }
    }
  }

  static void _validateUniqueIds(
    List<Map<String, dynamic>> records,
    String collection,
  ) {
    final ids = <String>{};
    for (final record in records) {
      final id = record['id'] as String;
      if (!ids.add(id)) {
        throw BackupValidationException(
          '$collection contains duplicate ID: $id.',
        );
      }
    }
  }

  static void _validateTombstoneIds(BackupEnvelope envelope) {
    final recordIds = <String, Set<String>>{
      workoutStorageKey: envelope.workouts
          .map((record) => record['id'] as String)
          .toSet(),
      savedTimerStorageKey: envelope.savedTimers
          .map((record) => record['id'] as String)
          .toSet(),
      historyStorageKey: envelope.history
          .map((record) => record['id'] as String)
          .toSet(),
    };
    final activeKeyByTombstoneKey = <String, String>{
      deletedWorkoutStorageKey: workoutStorageKey,
      deletedSavedTimerStorageKey: savedTimerStorageKey,
      deletedHistoryStorageKey: historyStorageKey,
    };
    for (final entry in envelope.tombstones.entries) {
      final ids = entry.value;
      if (ids.any((id) => id.trim().isEmpty)) {
        throw BackupValidationException(
          'Tombstones in ${entry.key} contain an empty ID.',
        );
      }
      final records = recordIds[activeKeyByTombstoneKey[entry.key]];
      if (records != null && ids.any(records.contains)) {
        throw BackupValidationException(
          'Tombstones in ${entry.key} overlap active records.',
        );
      }
    }
  }

  static void _validateRetentionIds(BackupEnvelope envelope) {
    final workoutIds = envelope.workouts
        .map((record) => record['id'] as String)
        .toSet();
    final favoriteIds = envelope.retention[favoriteWorkoutStorageKey];
    final recentIds = envelope.retention[recentWorkoutStorageKey];
    for (final entry in <MapEntry<String, Object?>>[
      MapEntry(favoriteWorkoutStorageKey, favoriteIds),
      MapEntry(recentWorkoutStorageKey, recentIds),
    ]) {
      if (entry.value is! List) continue;
      final ids = (entry.value as List).whereType<String>();
      if (ids.any((id) => !workoutIds.contains(id))) {
        throw BackupValidationException(
          '${entry.key} contains an unknown workout ID.',
        );
      }
    }
  }

  static void _validateRecordJson(
    List<Map<String, dynamic>> records,
    String collection,
  ) {
    for (final record in records) {
      try {
        jsonEncode(record);
      } on Object catch (error) {
        throw BackupValidationException(
          '$collection contains a record that cannot be encoded: $error',
        );
      }
    }
  }

  static void _requireId(
    List<Map<String, dynamic>> records,
    String collection,
  ) {
    for (final record in records) {
      final id = record['id'];
      if (id is! String || id.isEmpty) {
        throw BackupValidationException(
          '$collection contains a record without a stable ID.',
        );
      }
    }
  }

  static Object? _decode(String encoded) {
    try {
      return jsonDecode(encoded);
    } on FormatException catch (error) {
      throw BackupValidationException('Backup is not valid JSON: $error');
    }
  }

  static List<Map<String, dynamic>> _decodeRecords(
    SharedPreferences prefs,
    String key,
  ) {
    final values = prefs.getStringList(key) ?? const <String>[];
    final result = <Map<String, dynamic>>[];
    for (final value in values) {
      final decoded = _decode(value);
      if (decoded is! Map) {
        throw BackupValidationException('Local $key contains invalid data.');
      }
      result.add(Map<String, dynamic>.from(decoded));
    }
    return result;
  }

  static Future<void> _writeRecords(
    SharedPreferences prefs,
    String key,
    List<Map<String, dynamic>> records,
  ) async {
    // Validate every record before the first storage write so malformed
    // imports cannot leave a partially replaced dataset.
    final encoded = records
        .map((record) {
          try {
            return jsonEncode(record);
          } on Object catch (error) {
            throw BackupValidationException('Invalid record in $key: $error');
          }
        })
        .toList(growable: false);
    await prefs.setStringList(key, encoded);
  }

  static Future<void> _writeTombstones(
    SharedPreferences prefs,
    Map<String, List<String>> tombstones,
  ) async {
    for (final key in <String>[
      deletedWorkoutStorageKey,
      deletedSavedTimerStorageKey,
      deletedHistoryStorageKey,
    ]) {
      await prefs.setStringList(key, tombstones[key] ?? const <String>[]);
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

  static Future<void> _restorePrevious(
    SharedPreferences prefs,
    Map<String, Object?> previous,
  ) async {
    for (final entry in previous.entries) {
      final value = entry.value;
      if (value == null) {
        await prefs.remove(entry.key);
      } else if (value is List<String>) {
        await prefs.setStringList(entry.key, value);
      } else if (value is bool) {
        await prefs.setBool(entry.key, value);
      } else if (value is int) {
        await prefs.setInt(entry.key, value);
      } else if (value is double) {
        await prefs.setDouble(entry.key, value);
      } else if (value is String) {
        await prefs.setString(entry.key, value);
      }
    }
  }
}
