import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';
import '../models/saved_timer.dart';
import '../models/workout.dart';
import '../models/workout_history.dart';
import 'backup_service.dart';
import 'settings_service.dart';
import 'sync_backend.dart';
import 'sync_mutation_gate.dart';
import 'sync_queue.dart';
import 'sync_reconciler.dart';

/// Provides optional Firebase synchronization for user-owned workout data.
///
/// Local persistence remains the source of truth when Firebase is unavailable.
/// This keeps the app usable on platforms without Firebase configuration and
/// while the device is offline.
class _SyncConflict {
  final SyncCollection collection;
  final String recordId;
  final SyncConflictSource chosenSource;
  final DateTime? localUpdatedAt;
  final DateTime? remoteUpdatedAt;

  const _SyncConflict({
    required this.collection,
    required this.recordId,
    required this.chosenSource,
    required this.localUpdatedAt,
    required this.remoteUpdatedAt,
  });
}

class BackendService implements SyncBackend {
  static final BackendService _instance = BackendService._internal();
  static const int _maxBatchOperations = 450;

  factory BackendService() => _instance;

  BackendService._internal();

  Future<bool>? _initialization;
  FirebaseFirestore? _firestore;
  String? _userId;
  bool _isAvailable = false;
  Future<bool>? _syncInProgress;
  final SyncMutationGate _mutationGate = SyncMutationGate();
  final SyncMutationGate _remoteWriteGate = SyncMutationGate();
  final SyncMutationGate _remoteSettingsWriteGate = SyncMutationGate();
  final List<_SyncConflict> _pendingConflictWrites = <_SyncConflict>[];

  @override
  bool get isAvailable => _isAvailable;
  String? get userId => _userId;

  Future<bool> get isReady async => _ready();

  @override
  Future<bool> initialize() {
    if (!_supportsFirebasePlatform()) {
      return Future.value(false);
    }
    return _initialization ??= _initialize().timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        debugPrint('Backend initialization timed out; using local storage.');
        _isAvailable = false;
        _initialization = null;
        return false;
      },
    );
  }

  bool _supportsFirebasePlatform() {
    return kIsWeb ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<bool> _initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: kIsWeb || defaultTargetPlatform == TargetPlatform.iOS
              ? DefaultFirebaseOptions.currentPlatform
              : null,
        );
      }

      final auth = FirebaseAuth.instance;
      var user = auth.currentUser;
      user ??= (await auth.signInAnonymously()).user;
      if (user == null) {
        debugPrint('Firebase anonymous authentication returned no user.');
        return false;
      }

      _firestore = FirebaseFirestore.instance;
      _userId = user.uid;
      _isAvailable = true;
      debugPrint('Firebase backend ready for user ${user.uid}.');
      return true;
    } catch (error, stackTrace) {
      _isAvailable = false;
      _initialization = null;
      debugPrint('Firebase backend unavailable: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  Future<bool> _ready() async {
    if (!_isAvailable) {
      await initialize();
    }
    return _isAvailable && _firestore != null && _userId != null;
  }

  CollectionReference<Map<String, dynamic>> _collection(String name) {
    return _firestore!.collection('users').doc(_userId).collection(name);
  }

  DocumentReference<Map<String, dynamic>> get _settingsDocument {
    return _firestore!
        .collection('users')
        .doc(_userId)
        .collection('settings')
        .doc('app');
  }

  Future<void> _commitBatches<T>(
    Iterable<T> values,
    void Function(WriteBatch batch, T value) addOperation,
  ) async {
    final items = values.toList(growable: false);
    for (var start = 0; start < items.length; start += _maxBatchOperations) {
      final end = (start + _maxBatchOperations < items.length)
          ? start + _maxBatchOperations
          : items.length;
      final batch = _firestore!.batch();
      for (var index = start; index < end; index++) {
        addOperation(batch, items[index]);
      }
      await batch.commit();
    }
  }

  Future<List<T>> _filterCurrentRecords<T>(
    Iterable<T> records, {
    required String storageKey,
    required String tombstoneKey,
    required String Function(T record) idOf,
    required Map<String, dynamic> Function(T record) jsonOf,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final tombstones = SyncQueue.readIds(prefs, tombstoneKey);
    final local = <String, Map<String, dynamic>>{};
    for (final encoded in prefs.getStringList(storageKey) ?? const <String>[]) {
      try {
        final decoded = jsonDecode(encoded);
        if (decoded is Map && decoded['id'] is String) {
          local[decoded['id'] as String] = Map<String, dynamic>.from(decoded);
        }
      } on Object catch (_) {
        continue;
      }
    }
    return records
        .where((record) {
          final id = idOf(record);
          final localValue = local[id];
          return !tombstones.contains(id) &&
              localValue != null &&
              _jsonEquals(localValue, jsonOf(record));
        })
        .toList(growable: false);
  }

  Future<bool> _deleteDocuments(
    String collectionName,
    Iterable<String> ids,
    String tombstoneKey,
  ) {
    final requestedIds = ids.toSet();
    return _remoteWriteGate.run(() async {
      final prefs = await SharedPreferences.getInstance();
      final activeTombstones = SyncQueue.readIds(prefs, tombstoneKey);
      final safeIds = requestedIds.intersection(activeTombstones);
      if (safeIds.isEmpty) return true;
      if (!await _ready()) return false;

      try {
        await _commitBatches<String>(safeIds, (batch, id) {
          batch.delete(_collection(collectionName).doc(id));
        });
        return true;
      } catch (error, stackTrace) {
        debugPrint(
          'Failed to batch delete $collectionName from Firebase: $error',
        );
        debugPrint('$stackTrace');
        return false;
      }
    });
  }

  @override
  Future<Map<String, dynamic>?> fetchSettings() async {
    if (!await _ready()) {
      return null;
    }

    try {
      final snapshot = await _settingsDocument.get();
      if (!snapshot.exists || snapshot.data() == null) {
        return <String, dynamic>{};
      }
      return _normalizeSettings(snapshot.data()!);
    } catch (error, stackTrace) {
      debugPrint('Failed to fetch settings from Firebase: $error');
      debugPrint('$stackTrace');
      return null;
    }
  }

  Map<String, dynamic> _normalizeSettings(Map<String, dynamic> source) {
    final normalized = <String, dynamic>{};
    for (final key in supportedSettingKeys) {
      final value = source[key];
      if (value != null && SettingsService.isValidValue(key, value)) {
        normalized[key] = value;
      }
    }

    final timestamps = <String, String>{};
    final rawTimestamps = source[settingsUpdatedAtField];
    if (rawTimestamps is Map) {
      for (final entry in rawTimestamps.entries) {
        final key = entry.key;
        if (key is! String || !SettingsService.isSupportedKey(key)) {
          continue;
        }
        final timestamp = _remoteDateTime(entry.value);
        if (timestamp != null) {
          timestamps[key] = timestamp.toIso8601String();
        }
      }
    }
    final documentUpdatedAt = _remoteDateTime(
      source[settingsDocumentUpdatedAtField],
    );
    if (documentUpdatedAt != null) {
      normalized[settingsDocumentUpdatedAtField] = documentUpdatedAt
          .toIso8601String();
      for (final key in normalized.keys.toList()) {
        if (SettingsService.isSupportedKey(key) &&
            !timestamps.containsKey(key)) {
          timestamps[key] = documentUpdatedAt.toIso8601String();
        }
      }
    }
    if (timestamps.isNotEmpty) {
      normalized[settingsUpdatedAtField] = timestamps;
    }
    return normalized;
  }

  DateTime? _remoteDateTime(Object? value) {
    if (value is Timestamp) return value.toDate().toUtc();
    if (value is DateTime) return value.toUtc();
    if (value is String) return DateTime.tryParse(value)?.toUtc();
    return null;
  }

  Map<String, DateTime> _readRemoteSettingTimes(Map<String, dynamic> settings) {
    final result = <String, DateTime>{};
    final raw = settings[settingsUpdatedAtField];
    if (raw is Map) {
      for (final entry in raw.entries) {
        final key = entry.key;
        if (key is! String || !SettingsService.isSupportedKey(key)) continue;
        final timestamp = _remoteDateTime(entry.value);
        if (timestamp != null) result[key] = timestamp;
      }
    }
    final fallback = _remoteDateTime(settings[settingsDocumentUpdatedAtField]);
    if (fallback != null) {
      for (final key in settings.keys) {
        if (SettingsService.isSupportedKey(key)) {
          result[key] ??= fallback;
        }
      }
    }
    return result;
  }

  @override
  Future<bool> synchronizeSettings({SharedPreferences? preferences}) async {
    final prefs = preferences ?? await SharedPreferences.getInstance();
    if (!await _ready()) return false;
    final remoteSettings = await fetchSettings();
    if (remoteSettings == null) return false;
    return _synchronizeSettings(prefs, remoteSettings);
  }

  @override
  Future<bool> persistLocalSettings(
    Map<String, dynamic> values, {
    SharedPreferences? preferences,
    DateTime? updatedAt,
  }) async {
    SettingsService.validate(values);
    final prefs = preferences ?? await SharedPreferences.getInstance();
    final timestamps = await _mutationGate.run(() async {
      await SettingsService.writeLocal(prefs, values, updatedAt: updatedAt);
      for (final key in values.keys) {
        await SyncQueue.markPending(prefs, SyncCollection.settings, key);
      }
      final currentTimes = SettingsService.readUpdatedAt(prefs);
      return {
        for (final key in values.keys)
          if (currentTimes[key] != null) key: currentTimes[key]!,
      };
    });

    final synced = await saveSettings(values, updatedAtByKey: timestamps);
    if (synced) {
      await _mutationGate.run(() async {
        final currentValues = SettingsService.readValues(prefs);
        final currentTimes = SettingsService.readUpdatedAt(prefs);
        final unchangedKeys = values.keys.where(
          (key) =>
              currentValues[key] == values[key] &&
              currentTimes[key] == timestamps[key],
        );
        await SyncQueue.clearPending(
          prefs,
          SyncCollection.settings,
          unchangedKeys,
        );
        if (SyncQueue.pendingCount(prefs) == 0) {
          await SyncQueue.markSynced(prefs);
        }
      });
    } else {
      await SyncQueue.recordError(
        prefs,
        'Settings sync is queued until Firebase is available.',
      );
    }
    return synced;
  }

  Future<bool> _synchronizeSettings(
    SharedPreferences prefs,
    Map<String, dynamic> remoteSettings,
  ) async {
    final result = await _mutationGate.run(() async {
      await SettingsService.ensureUpdatedAt(
        prefs,
        at: SyncReconciler.legacyTimestamp,
      );
      final localValues = SettingsService.readValues(prefs);
      final localTimes = SettingsService.readUpdatedAt(prefs);
      final remoteValues = <String, dynamic>{
        for (final key in supportedSettingKeys)
          if (remoteSettings[key] != null &&
              SettingsService.isValidValue(key, remoteSettings[key]))
            key: remoteSettings[key],
      };
      final remoteTimes = _readRemoteSettingTimes(remoteSettings);
      final pending = SyncQueue.readPending(prefs, SyncCollection.settings);
      final merged = SyncReconciler.mergeSettings(
        localValues: localValues,
        localTimes: localTimes,
        remoteValues: remoteValues,
        remoteTimes: remoteTimes,
        pendingKeys: pending,
      );
      for (final conflict in merged.conflicts) {
        _queueConflict(
          prefs,
          collection: SyncCollection.settings,
          recordId: conflict.recordId,
          chosenSource: conflict.chosenSource == SyncMergeSource.local
              ? SyncConflictSource.local
              : SyncConflictSource.remote,
          localUpdatedAt: conflict.localUpdatedAt,
          remoteUpdatedAt: conflict.remoteUpdatedAt,
        );
      }

      final values = {
        for (final entry in merged.values.entries)
          if (SettingsService.isValidValue(entry.key, entry.value))
            entry.key: entry.value,
      };
      final times = {
        for (final key in values.keys)
          if (merged.updatedAtByKey[key] != null)
            key: merged.updatedAtByKey[key]!,
      };
      await SettingsService.writeLocal(prefs, values, updatedAtByKey: times);
      return (values: values, times: times, pending: pending);
    });

    if (result.values.isNotEmpty &&
        !await saveSettings(result.values, updatedAtByKey: result.times)) {
      return false;
    }
    await _mutationGate.run(() async {
      final currentValues = SettingsService.readValues(prefs);
      final currentTimes = SettingsService.readUpdatedAt(prefs);
      final unchangedKeys = result.pending.where(
        (key) =>
            currentValues[key] == result.values[key] &&
            currentTimes[key] == result.times[key],
      );
      await SyncQueue.clearPending(
        prefs,
        SyncCollection.settings,
        unchangedKeys,
      );
      if (SyncQueue.pendingCount(prefs) == 0) {
        await SyncQueue.markSynced(prefs);
      }
    });
    await _flushConflictWrites();
    return true;
  }

  @override
  Future<T> runLocalMutation<T>(Future<T> Function() mutation) {
    return _mutationGate.run(mutation);
  }

  @override
  Future<bool> syncLocalData() {
    return _syncInProgress ??= _syncLocalData().whenComplete(
      () => _syncInProgress = null,
    );
  }

  Future<bool> _syncLocalData() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await _ready()) return false;

    try {
      final remoteSettings = await fetchSettings();
      if (remoteSettings == null ||
          !await _synchronizeSettings(prefs, remoteSettings)) {
        return false;
      }
      final remoteWorkouts = await fetchWorkouts();
      final remoteTimers = await fetchSavedTimers();
      final remoteHistory = await fetchWorkoutHistory();
      if (remoteWorkouts == null ||
          remoteTimers == null ||
          remoteHistory == null) {
        return false;
      }

      final localWorkouts = _readLocalWorkouts(prefs);
      final localTimers = _readLocalTimers(prefs);
      final localHistory = _readLocalHistory(prefs);
      await _mutationGate.run(() async {
        final currentWorkouts = _readLocalWorkouts(prefs);
        final currentTimers = _readLocalTimers(prefs);
        final currentHistory = _readLocalHistory(prefs);
        await _migrateLegacyRecordTimestamps(
          prefs,
          currentWorkouts,
          currentTimers,
          currentHistory,
        );
        localWorkouts
          ..clear()
          ..addAll(currentWorkouts);
        localTimers
          ..clear()
          ..addAll(currentTimers);
        localHistory
          ..clear()
          ..addAll(currentHistory);
      });
      final pendingWorkoutIds = SyncQueue.readPending(
        prefs,
        SyncCollection.workouts,
      );
      final pendingTimerIds = SyncQueue.readPending(
        prefs,
        SyncCollection.savedTimers,
      );
      final pendingHistoryIds = SyncQueue.readPending(
        prefs,
        SyncCollection.history,
      );
      final pendingWorkoutDeletes = SyncQueue.readIds(
        prefs,
        deletedWorkoutStorageKey,
      );
      final pendingTimerDeletes = SyncQueue.readIds(
        prefs,
        deletedSavedTimerStorageKey,
      );
      final pendingHistoryDeletes = SyncQueue.readIds(
        prefs,
        deletedHistoryStorageKey,
      );
      localWorkouts.removeWhere(
        (record) => pendingWorkoutDeletes.contains(record.id),
      );
      localTimers.removeWhere(
        (record) => pendingTimerDeletes.contains(record.id),
      );
      localHistory.removeWhere(
        (record) => pendingHistoryDeletes.contains(record.id),
      );
      remoteWorkouts.removeWhere(
        (record) => pendingWorkoutDeletes.contains(record.id),
      );
      remoteTimers.removeWhere(
        (record) => pendingTimerDeletes.contains(record.id),
      );
      remoteHistory.removeWhere(
        (record) => pendingHistoryDeletes.contains(record.id),
      );

      if (!await deleteWorkouts(pendingWorkoutDeletes) ||
          !await deleteSavedTimers(pendingTimerDeletes) ||
          !await deleteWorkoutHistoryEntries(pendingHistoryDeletes)) {
        return false;
      }

      final mergedWorkouts = _mergeWorkouts(
        prefs,
        localWorkouts,
        remoteWorkouts,
        pendingIds: pendingWorkoutIds,
      );
      final mergedTimers = _mergeTimers(
        prefs,
        localTimers,
        remoteTimers,
        pendingIds: pendingTimerIds,
      );
      final mergedHistory = _mergeHistory(
        prefs,
        localHistory,
        remoteHistory,
        pendingIds: pendingHistoryIds,
      );

      // Remote calls are asynchronous. Local mutations can land while fetches
      // are in flight, so refresh local values and markers before committing.
      final latestLocalWorkouts = _readLocalWorkouts(prefs);
      final latestLocalTimers = _readLocalTimers(prefs);
      final latestLocalHistory = _readLocalHistory(prefs);
      final latestPendingWorkoutIds = SyncQueue.readPending(
        prefs,
        SyncCollection.workouts,
      );
      final latestPendingTimerIds = SyncQueue.readPending(
        prefs,
        SyncCollection.savedTimers,
      );
      final latestPendingHistoryIds = SyncQueue.readPending(
        prefs,
        SyncCollection.history,
      );
      final latestWorkoutDeletes = SyncQueue.readIds(
        prefs,
        deletedWorkoutStorageKey,
      );
      final latestTimerDeletes = SyncQueue.readIds(
        prefs,
        deletedSavedTimerStorageKey,
      );
      final latestHistoryDeletes = SyncQueue.readIds(
        prefs,
        deletedHistoryStorageKey,
      );
      latestLocalWorkouts.removeWhere(
        (record) => latestWorkoutDeletes.contains(record.id),
      );
      latestLocalTimers.removeWhere(
        (record) => latestTimerDeletes.contains(record.id),
      );
      latestLocalHistory.removeWhere(
        (record) => latestHistoryDeletes.contains(record.id),
      );
      final safeWorkouts = _mergeWorkouts(
        prefs,
        latestLocalWorkouts,
        mergedWorkouts,
        pendingIds: latestPendingWorkoutIds,
      )..removeWhere((record) => latestWorkoutDeletes.contains(record.id));
      final safeTimers = _mergeTimers(
        prefs,
        latestLocalTimers,
        mergedTimers,
        pendingIds: latestPendingTimerIds,
      )..removeWhere((record) => latestTimerDeletes.contains(record.id));
      final safeHistory = _mergeHistory(
        prefs,
        latestLocalHistory,
        mergedHistory,
        pendingIds: latestPendingHistoryIds,
      )..removeWhere((record) => latestHistoryDeletes.contains(record.id));

      final prepared = await _mutationGate.run(() async {
        final currentWorkouts = _readLocalWorkouts(prefs);
        final currentTimers = _readLocalTimers(prefs);
        final currentHistory = _readLocalHistory(prefs);
        final currentPendingWorkouts = SyncQueue.readPending(
          prefs,
          SyncCollection.workouts,
        );
        final currentPendingTimers = SyncQueue.readPending(
          prefs,
          SyncCollection.savedTimers,
        );
        final currentPendingHistory = SyncQueue.readPending(
          prefs,
          SyncCollection.history,
        );
        final currentWorkoutDeletes = SyncQueue.readIds(
          prefs,
          deletedWorkoutStorageKey,
        );
        final currentTimerDeletes = SyncQueue.readIds(
          prefs,
          deletedSavedTimerStorageKey,
        );
        final currentHistoryDeletes = SyncQueue.readIds(
          prefs,
          deletedHistoryStorageKey,
        );
        final workouts = _mergeWorkouts(
          prefs,
          currentWorkouts,
          safeWorkouts,
          pendingIds: currentPendingWorkouts,
        )..removeWhere((record) => currentWorkoutDeletes.contains(record.id));
        final timers = _mergeTimers(
          prefs,
          currentTimers,
          safeTimers,
          pendingIds: currentPendingTimers,
        )..removeWhere((record) => currentTimerDeletes.contains(record.id));
        final history = _mergeHistory(
          prefs,
          currentHistory,
          safeHistory,
          pendingIds: currentPendingHistory,
        )..removeWhere((record) => currentHistoryDeletes.contains(record.id));
        await _saveLocalCollections(prefs, workouts, timers, history);
        return (workouts: workouts, timers: timers, history: history);
      });

      // Commit merged winners locally first, so filtered remote writes cannot
      // resurrect stale values or skip records selected from the remote side.
      if (!await saveWorkouts(prepared.workouts) ||
          !await saveSavedTimers(prepared.timers) ||
          !await saveWorkoutHistoryEntries(prepared.history)) {
        return false;
      }
      final committed = await _mutationGate.run(() async {
        final commitWorkouts = _readLocalWorkouts(prefs);
        final commitTimers = _readLocalTimers(prefs);
        final commitHistory = _readLocalHistory(prefs);
        final commitPendingWorkouts = SyncQueue.readPending(
          prefs,
          SyncCollection.workouts,
        );
        final commitPendingTimers = SyncQueue.readPending(
          prefs,
          SyncCollection.savedTimers,
        );
        final commitPendingHistory = SyncQueue.readPending(
          prefs,
          SyncCollection.history,
        );
        final commitWorkoutDeletes = SyncQueue.readIds(
          prefs,
          deletedWorkoutStorageKey,
        );
        final commitTimerDeletes = SyncQueue.readIds(
          prefs,
          deletedSavedTimerStorageKey,
        );
        final commitHistoryDeletes = SyncQueue.readIds(
          prefs,
          deletedHistoryStorageKey,
        );
        final durableWorkouts = _mergeWorkouts(
          prefs,
          commitWorkouts,
          prepared.workouts,
          pendingIds: commitPendingWorkouts,
        )..removeWhere((record) => commitWorkoutDeletes.contains(record.id));
        final durableTimers = _mergeTimers(
          prefs,
          commitTimers,
          prepared.timers,
          pendingIds: commitPendingTimers,
        )..removeWhere((record) => commitTimerDeletes.contains(record.id));
        final durableHistory = _mergeHistory(
          prefs,
          commitHistory,
          prepared.history,
          pendingIds: commitPendingHistory,
        )..removeWhere((record) => commitHistoryDeletes.contains(record.id));
        await _saveLocalCollections(
          prefs,
          durableWorkouts,
          durableTimers,
          durableHistory,
        );
        await _flushConflictWrites();

        final processedWorkoutDeletes = pendingWorkoutDeletes.intersection(
          commitWorkoutDeletes,
        );
        final processedTimerDeletes = pendingTimerDeletes.intersection(
          commitTimerDeletes,
        );
        final processedHistoryDeletes = pendingHistoryDeletes.intersection(
          commitHistoryDeletes,
        );
        await SyncQueue.clearPending(
          prefs,
          SyncCollection.workouts,
          _unchangedPendingIds<Workout>(
            pendingWorkoutIds,
            prepared.workouts,
            durableWorkouts,
            (record) => record.id,
            (record) => record.toJson(),
          ),
        );
        await SyncQueue.clearPending(
          prefs,
          SyncCollection.savedTimers,
          _unchangedPendingIds<SavedTimer>(
            pendingTimerIds,
            prepared.timers,
            durableTimers,
            (record) => record.id,
            (record) => record.toJson(),
          ),
        );
        await SyncQueue.clearPending(
          prefs,
          SyncCollection.history,
          _unchangedPendingIds<WorkoutHistory>(
            pendingHistoryIds,
            prepared.history,
            durableHistory,
            (record) => record.id,
            (record) => record.toJson(),
          ),
        );
        await SyncQueue.writeIds(
          prefs,
          deletedWorkoutStorageKey,
          SyncQueue.readIds(prefs, deletedWorkoutStorageKey)
            ..removeAll(processedWorkoutDeletes),
        );
        await SyncQueue.writeIds(
          prefs,
          deletedSavedTimerStorageKey,
          SyncQueue.readIds(prefs, deletedSavedTimerStorageKey)
            ..removeAll(processedTimerDeletes),
        );
        await SyncQueue.writeIds(
          prefs,
          deletedHistoryStorageKey,
          SyncQueue.readIds(prefs, deletedHistoryStorageKey)
            ..removeAll(processedHistoryDeletes),
        );
        await SyncQueue.markSynced(prefs);
        return true;
      });
      await _flushConflictWrites();
      return committed;
    } on Object catch (error, stackTrace) {
      debugPrint('Failed to synchronize local data: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  Future<void> _migrateLegacyRecordTimestamps(
    SharedPreferences prefs,
    List<Workout> workouts,
    List<SavedTimer> timers,
    List<WorkoutHistory> history,
  ) async {
    var changed = false;
    final migratedWorkouts = <Workout>[];
    for (final workout in workouts) {
      final value = workout.updatedAt == null
          ? workout.copyWith(updatedAt: SyncReconciler.legacyTimestamp)
          : workout;
      changed = changed || value.updatedAt != workout.updatedAt;
      migratedWorkouts.add(value);
    }
    final migratedTimers = <SavedTimer>[];
    for (final timer in timers) {
      final value = timer.updatedAt == null
          ? timer.copyWith(updatedAt: SyncReconciler.legacyTimestamp)
          : timer;
      changed = changed || value.updatedAt != timer.updatedAt;
      migratedTimers.add(value);
    }
    final migratedHistory = <WorkoutHistory>[];
    for (final entry in history) {
      final value = entry.updatedAt == null
          ? entry.copyWith(updatedAt: SyncReconciler.legacyTimestamp)
          : entry;
      changed = changed || value.updatedAt != entry.updatedAt;
      migratedHistory.add(value);
    }
    if (changed) {
      await _saveLocalCollections(
        prefs,
        migratedWorkouts,
        migratedTimers,
        migratedHistory,
      );
      workouts
        ..clear()
        ..addAll(migratedWorkouts);
      timers
        ..clear()
        ..addAll(migratedTimers);
      history
        ..clear()
        ..addAll(migratedHistory);
    }
  }

  Future<void> _saveLocalCollections(
    SharedPreferences prefs,
    List<Workout> workouts,
    List<SavedTimer> timers,
    List<WorkoutHistory> history,
  ) async {
    await prefs.setStringList(
      workoutStorageKey,
      workouts.map((record) => jsonEncode(record.toJson())).toList(),
    );
    await prefs.setStringList(
      savedTimerStorageKey,
      timers.map((record) => jsonEncode(record.toJson())).toList(),
    );
    await prefs.setStringList(
      historyStorageKey,
      history.map((record) => jsonEncode(record.toJson())).toList(),
    );
  }

  Set<String> _unchangedPendingIds<T>(
    Set<String> candidates,
    List<T> before,
    List<T> after,
    String Function(T record) idOf,
    Map<String, dynamic> Function(T record) jsonOf,
  ) {
    final beforeById = {for (final record in before) idOf(record): record};
    final afterById = {for (final record in after) idOf(record): record};
    return candidates.where((id) {
      final beforeRecord = beforeById[id];
      final afterRecord = afterById[id];
      return beforeRecord != null &&
          afterRecord != null &&
          _jsonEquals(jsonOf(beforeRecord), jsonOf(afterRecord));
    }).toSet();
  }

  bool _jsonEquals(Object? left, Object? right) {
    if (left is Map && right is Map) {
      if (left.length != right.length) return false;
      for (final key in left.keys) {
        if (!right.containsKey(key) || !_jsonEquals(left[key], right[key])) {
          return false;
        }
      }
      return true;
    }
    if (left is List && right is List) {
      if (left.length != right.length) return false;
      for (var index = 0; index < left.length; index++) {
        if (!_jsonEquals(left[index], right[index])) return false;
      }
      return true;
    }
    return left == right;
  }

  List<Workout> _mergeWorkouts(
    SharedPreferences prefs,
    List<Workout> local,
    List<Workout> remote, {
    Set<String> pendingIds = const <String>{},
  }) {
    return _mergeRecords(
      prefs: prefs,
      collection: SyncCollection.workouts,
      local: local,
      remote: remote,
      pendingIds: pendingIds,
      idOf: (record) => record.id,
      updatedAtOf: (record) => record.updatedAt,
      jsonOf: (record) => record.toJson(),
    );
  }

  List<SavedTimer> _mergeTimers(
    SharedPreferences prefs,
    List<SavedTimer> local,
    List<SavedTimer> remote, {
    Set<String> pendingIds = const <String>{},
  }) {
    return _mergeRecords(
      prefs: prefs,
      collection: SyncCollection.savedTimers,
      local: local,
      remote: remote,
      pendingIds: pendingIds,
      idOf: (record) => record.id,
      updatedAtOf: (record) => record.updatedAt ?? record.savedAt,
      jsonOf: (record) => record.toJson(),
    );
  }

  List<WorkoutHistory> _mergeHistory(
    SharedPreferences prefs,
    List<WorkoutHistory> local,
    List<WorkoutHistory> remote, {
    Set<String> pendingIds = const <String>{},
  }) {
    final values = _mergeRecords(
      prefs: prefs,
      collection: SyncCollection.history,
      local: local,
      remote: remote,
      pendingIds: pendingIds,
      idOf: (record) => record.id,
      updatedAtOf: (record) => record.updatedAt ?? record.completedAt,
      jsonOf: (record) => record.toJson(),
    );
    values.sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return values;
  }

  List<T> _mergeRecords<T>({
    required SharedPreferences prefs,
    required SyncCollection collection,
    required List<T> local,
    required List<T> remote,
    required Set<String> pendingIds,
    required String Function(T record) idOf,
    required DateTime? Function(T record) updatedAtOf,
    required Map<String, dynamic> Function(T record) jsonOf,
  }) {
    final merged = SyncReconciler.mergeRecords<T>(
      local: local,
      remote: remote,
      pendingIds: pendingIds,
      idOf: idOf,
      updatedAtOf: updatedAtOf,
      jsonOf: jsonOf,
    );
    for (final conflict in merged.conflicts) {
      _queueConflict(
        prefs,
        collection: collection,
        recordId: conflict.recordId,
        chosenSource: conflict.chosenSource == SyncMergeSource.local
            ? SyncConflictSource.local
            : SyncConflictSource.remote,
        localUpdatedAt: conflict.localUpdatedAt,
        remoteUpdatedAt: conflict.remoteUpdatedAt,
      );
    }
    return merged.records;
  }

  DateTime _recordUpdatedAt(DateTime? value) {
    return value?.toUtc() ?? SyncReconciler.legacyTimestamp;
  }

  void _queueConflict(
    SharedPreferences prefs, {
    required SyncCollection collection,
    required String recordId,
    required SyncConflictSource chosenSource,
    required DateTime? localUpdatedAt,
    required DateTime? remoteUpdatedAt,
  }) {
    _pendingConflictWrites.add(
      _SyncConflict(
        collection: collection,
        recordId: recordId,
        chosenSource: chosenSource,
        localUpdatedAt: localUpdatedAt,
        remoteUpdatedAt: remoteUpdatedAt,
      ),
    );
  }

  Future<void> _flushConflictWrites() async {
    final conflicts = List<_SyncConflict>.from(_pendingConflictWrites);
    _pendingConflictWrites.clear();
    if (conflicts.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    for (final conflict in conflicts) {
      await SyncQueue.recordConflict(
        prefs,
        collection: conflict.collection,
        recordId: conflict.recordId,
        chosenSource: conflict.chosenSource,
        localUpdatedAt: conflict.localUpdatedAt,
        remoteUpdatedAt: conflict.remoteUpdatedAt,
      );
    }
  }

  List<Workout> _readLocalWorkouts(SharedPreferences prefs) {
    final values = prefs.getStringList(workoutStorageKey) ?? const <String>[];
    return values
        .map((value) {
          try {
            return Workout.fromJson(jsonDecode(value));
          } on Object catch (_) {
            return null;
          }
        })
        .whereType<Workout>()
        .toList();
  }

  List<SavedTimer> _readLocalTimers(SharedPreferences prefs) {
    final values =
        prefs.getStringList(savedTimerStorageKey) ?? const <String>[];
    return values
        .map((value) {
          try {
            return SavedTimer.fromJson(jsonDecode(value));
          } on Object catch (_) {
            return null;
          }
        })
        .whereType<SavedTimer>()
        .toList();
  }

  List<WorkoutHistory> _readLocalHistory(SharedPreferences prefs) {
    final values = prefs.getStringList(historyStorageKey) ?? const <String>[];
    return values
        .map((value) {
          try {
            return WorkoutHistory.fromJson(jsonDecode(value));
          } on Object catch (_) {
            return null;
          }
        })
        .whereType<WorkoutHistory>()
        .toList();
  }

  Future<bool> saveSettings(
    Map<String, dynamic> settings, {
    Map<String, DateTime>? updatedAtByKey,
  }) async {
    SettingsService.validate(settings);
    final prefs = await SharedPreferences.getInstance();
    return _remoteSettingsWriteGate.run(() async {
      final localValues = SettingsService.readValues(prefs);
      final localTimes = SettingsService.readUpdatedAt(prefs);
      final currentValues = <String, dynamic>{};
      final currentTimes = <String, DateTime>{};
      for (final entry in settings.entries) {
        final expectedAt = updatedAtByKey?[entry.key];
        if (localValues[entry.key] != entry.value ||
            expectedAt == null ||
            localTimes[entry.key] != expectedAt) {
          continue;
        }
        currentValues[entry.key] = entry.value;
        currentTimes[entry.key] = expectedAt;
      }
      if (currentValues.isEmpty) return true;
      if (!await _ready()) return false;

      try {
        final existing = await _settingsDocument.get();
        final existingData = existing.data() ?? <String, dynamic>{};
        // The remote read may overlap a local settings edit. Re-filter after
        // the read and immediately before writing to avoid stale values.
        final latestState = await _mutationGate.run(() async {
          final latestValues = SettingsService.readValues(prefs);
          final latestTimes = SettingsService.readUpdatedAt(prefs);
          final values = <String, dynamic>{};
          final times = <String, DateTime>{};
          for (final entry in currentValues.entries) {
            final expectedAt = currentTimes[entry.key]!;
            if (latestValues[entry.key] != entry.value ||
                latestTimes[entry.key] != expectedAt) {
              continue;
            }
            values[entry.key] = entry.value;
            times[entry.key] = expectedAt;
          }
          return (values: values, times: times);
        });
        if (latestState.values.isEmpty) return true;
        final existingTimes = _readRemoteSettingTimes(
          _normalizeSettings(existingData),
        );
        final timestamps = <String, dynamic>{
          for (final entry in existingTimes.entries)
            entry.key: Timestamp.fromDate(entry.value),
          for (final entry in latestState.values.entries)
            entry.key: Timestamp.fromDate(latestState.times[entry.key]!),
        };
        await _settingsDocument.set({
          ...latestState.values,
          settingsUpdatedAtField: timestamps,
          settingsDocumentUpdatedAtField: Timestamp.fromDate(
            DateTime.now().toUtc(),
          ),
        }, SetOptions(merge: true));
        return true;
      } catch (error, stackTrace) {
        debugPrint('Failed to save settings to Firebase: $error');
        debugPrint('$stackTrace');
        return false;
      }
    });
  }

  Map<String, dynamic> _modelData(
    Map<String, dynamic> data,
    String documentId,
  ) {
    final normalized = Map<String, dynamic>.from(data);
    normalized['id'] ??= documentId;
    for (final key in const ['savedAt', 'completedAt', 'updatedAt']) {
      final value = normalized[key];
      if (value is Timestamp) {
        normalized[key] = value.toDate().toIso8601String();
      }
    }
    return normalized;
  }

  @override
  Future<List<Workout>?> fetchWorkouts() async {
    if (!await _ready()) return null;

    try {
      final snapshot = await _collection('workouts').get();
      return snapshot.docs.map((doc) {
        final data = _modelData(doc.data(), doc.id);
        return Workout.fromJson(data);
      }).toList();
    } catch (error, stackTrace) {
      debugPrint('Failed to fetch workouts from Firebase: $error');
      debugPrint('$stackTrace');
      return null;
    }
  }

  @override
  Future<bool> saveWorkout(Workout workout) {
    return _remoteWriteGate.run(() async {
      final current = await _filterCurrentRecords<Workout>(
        [workout],
        storageKey: workoutStorageKey,
        tombstoneKey: deletedWorkoutStorageKey,
        idOf: (record) => record.id,
        jsonOf: (record) => record.toJson(),
      );
      if (current.isEmpty) return true;
      if (!await _ready()) return false;

      try {
        await _collection('workouts').doc(workout.id).set({
          ...workout.toJson(),
          'updatedAt': Timestamp.fromDate(_recordUpdatedAt(workout.updatedAt)),
        });
        return true;
      } catch (error, stackTrace) {
        debugPrint('Failed to save workout to Firebase: $error');
        debugPrint('$stackTrace');
        return false;
      }
    });
  }

  @override
  Future<bool> saveWorkouts(Iterable<Workout> workouts) {
    return _remoteWriteGate.run(() async {
      final current = await _filterCurrentRecords<Workout>(
        workouts,
        storageKey: workoutStorageKey,
        tombstoneKey: deletedWorkoutStorageKey,
        idOf: (record) => record.id,
        jsonOf: (record) => record.toJson(),
      );
      if (current.isEmpty) return true;
      if (!await _ready()) return false;

      try {
        await _commitBatches<Workout>(current, (batch, workout) {
          batch.set(_collection('workouts').doc(workout.id), {
            ...workout.toJson(),
            'updatedAt': Timestamp.fromDate(
              _recordUpdatedAt(workout.updatedAt),
            ),
          });
        });
        return true;
      } catch (error, stackTrace) {
        debugPrint('Failed to batch save workouts to Firebase: $error');
        debugPrint('$stackTrace');
        return false;
      }
    });
  }

  @override
  Future<bool> deleteWorkouts(Iterable<String> ids) {
    return _deleteDocuments('workouts', ids, deletedWorkoutStorageKey);
  }

  @override
  Future<bool> deleteWorkout(String id) {
    return deleteWorkouts([id]);
  }

  @override
  Future<List<SavedTimer>?> fetchSavedTimers() async {
    if (!await _ready()) return null;

    try {
      final snapshot = await _collection('saved_timers').get();
      return snapshot.docs.map((doc) {
        final data = _modelData(doc.data(), doc.id);
        return SavedTimer.fromJson(data);
      }).toList();
    } catch (error, stackTrace) {
      debugPrint('Failed to fetch saved timers from Firebase: $error');
      debugPrint('$stackTrace');
      return null;
    }
  }

  @override
  Future<bool> saveSavedTimer(SavedTimer timer) {
    return _remoteWriteGate.run(() async {
      final current = await _filterCurrentRecords<SavedTimer>(
        [timer],
        storageKey: savedTimerStorageKey,
        tombstoneKey: deletedSavedTimerStorageKey,
        idOf: (record) => record.id,
        jsonOf: (record) => record.toJson(),
      );
      if (current.isEmpty) return true;
      if (!await _ready()) return false;

      try {
        await _collection('saved_timers').doc(timer.id).set({
          ...timer.toJson(),
          'savedAt': Timestamp.fromDate(timer.savedAt),
          'updatedAt': Timestamp.fromDate(_recordUpdatedAt(timer.updatedAt)),
        });
        return true;
      } catch (error, stackTrace) {
        debugPrint('Failed to save timer to Firebase: $error');
        debugPrint('$stackTrace');
        return false;
      }
    });
  }

  @override
  Future<bool> saveSavedTimers(Iterable<SavedTimer> timers) {
    return _remoteWriteGate.run(() async {
      final current = await _filterCurrentRecords<SavedTimer>(
        timers,
        storageKey: savedTimerStorageKey,
        tombstoneKey: deletedSavedTimerStorageKey,
        idOf: (record) => record.id,
        jsonOf: (record) => record.toJson(),
      );
      if (current.isEmpty) return true;
      if (!await _ready()) return false;

      try {
        await _commitBatches<SavedTimer>(current, (batch, timer) {
          batch.set(_collection('saved_timers').doc(timer.id), {
            ...timer.toJson(),
            'savedAt': Timestamp.fromDate(timer.savedAt),
            'updatedAt': Timestamp.fromDate(_recordUpdatedAt(timer.updatedAt)),
          });
        });
        return true;
      } catch (error, stackTrace) {
        debugPrint('Failed to batch save timers to Firebase: $error');
        debugPrint('$stackTrace');
        return false;
      }
    });
  }

  @override
  Future<bool> deleteSavedTimers(Iterable<String> ids) {
    return _deleteDocuments('saved_timers', ids, deletedSavedTimerStorageKey);
  }

  @override
  Future<bool> deleteSavedTimer(String id) {
    return deleteSavedTimers([id]);
  }

  @override
  Future<List<WorkoutHistory>?> fetchWorkoutHistory() async {
    if (!await _ready()) return null;

    try {
      final snapshot = await _collection('workout_history').get();
      final history = snapshot.docs.map((doc) {
        final data = _modelData(doc.data(), doc.id);
        return WorkoutHistory.fromJson(data);
      }).toList();
      history.sort((a, b) => b.completedAt.compareTo(a.completedAt));
      return history;
    } catch (error, stackTrace) {
      debugPrint('Failed to fetch workout history from Firebase: $error');
      debugPrint('$stackTrace');
      return null;
    }
  }

  @override
  Future<bool> saveWorkoutHistory(WorkoutHistory entry) {
    return _remoteWriteGate.run(() async {
      final current = await _filterCurrentRecords<WorkoutHistory>(
        [entry],
        storageKey: historyStorageKey,
        tombstoneKey: deletedHistoryStorageKey,
        idOf: (record) => record.id,
        jsonOf: (record) => record.toJson(),
      );
      if (current.isEmpty) return true;
      if (!await _ready()) return false;

      try {
        await _collection('workout_history').doc(entry.id).set({
          ...entry.toJson(),
          'completedAt': Timestamp.fromDate(entry.completedAt),
          'updatedAt': Timestamp.fromDate(_recordUpdatedAt(entry.updatedAt)),
        });
        return true;
      } catch (error, stackTrace) {
        debugPrint('Failed to save workout history to Firebase: $error');
        debugPrint('$stackTrace');
        return false;
      }
    });
  }

  @override
  Future<bool> saveWorkoutHistoryEntries(Iterable<WorkoutHistory> entries) {
    return _remoteWriteGate.run(() async {
      final current = await _filterCurrentRecords<WorkoutHistory>(
        entries,
        storageKey: historyStorageKey,
        tombstoneKey: deletedHistoryStorageKey,
        idOf: (record) => record.id,
        jsonOf: (record) => record.toJson(),
      );
      if (current.isEmpty) return true;
      if (!await _ready()) return false;

      try {
        await _commitBatches<WorkoutHistory>(current, (batch, entry) {
          batch.set(_collection('workout_history').doc(entry.id), {
            ...entry.toJson(),
            'completedAt': Timestamp.fromDate(entry.completedAt),
            'updatedAt': Timestamp.fromDate(_recordUpdatedAt(entry.updatedAt)),
          });
        });
        return true;
      } catch (error, stackTrace) {
        debugPrint('Failed to batch save workout history to Firebase: $error');
        debugPrint('$stackTrace');
        return false;
      }
    });
  }

  @override
  Future<bool> deleteWorkoutHistoryEntries(Iterable<String> ids) {
    return _deleteDocuments('workout_history', ids, deletedHistoryStorageKey);
  }

  @override
  Future<bool> deleteWorkoutHistory(String id) {
    return deleteWorkoutHistoryEntries([id]);
  }
}

final backendServiceProvider = Provider<BackendService>((ref) {
  return BackendService();
});

final syncBackendProvider = Provider<SyncBackend>((ref) {
  return ref.watch(backendServiceProvider);
});
