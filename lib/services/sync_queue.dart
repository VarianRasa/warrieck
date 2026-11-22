import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'backup_service.dart';

enum SyncCollection { workouts, savedTimers, history, settings }

enum SyncConflictSource { local, remote }

class SyncStatusSnapshot {
  final bool backendAvailable;
  final bool syncing;
  final String? lastError;
  final DateTime? lastSyncedAt;
  final int pendingOperationCount;
  final int conflictCount;

  const SyncStatusSnapshot({
    required this.backendAvailable,
    required this.syncing,
    required this.lastError,
    required this.lastSyncedAt,
    required this.pendingOperationCount,
    required this.conflictCount,
  });

  bool get hasQueuedOperations => pendingOperationCount > 0;

  bool get isSynced =>
      backendAvailable && !syncing && lastError == null && !hasQueuedOperations;
}

const syncPendingPrefix = 'sync_pending_';
const syncLastSyncedAtStorageKey = 'sync_last_synced_at';
const syncLastErrorStorageKey = 'sync_last_error';
const syncConflictsStorageKey = 'sync_conflicts';

class SyncQueue {
  const SyncQueue._();

  static const int _maxConflictRecords = 50;

  static String pendingKey(SyncCollection collection) {
    return '$syncPendingPrefix${collection.name}';
  }

  static Set<String> readIds(SharedPreferences prefs, String key) {
    return (prefs.getStringList(key) ?? const <String>[]).toSet();
  }

  static Future<void> writeIds(
    SharedPreferences prefs,
    String key,
    Set<String> ids,
  ) async {
    final sortedIds = ids.toList()..sort();
    await prefs.setStringList(key, sortedIds);
  }

  static Set<String> readPending(
    SharedPreferences prefs,
    SyncCollection collection,
  ) {
    return readIds(prefs, pendingKey(collection));
  }

  static Future<void> markPending(
    SharedPreferences prefs,
    SyncCollection collection,
    String recordId,
  ) async {
    if (recordId.trim().isEmpty) return;
    final ids = readPending(prefs, collection)..add(recordId);
    await writeIds(prefs, pendingKey(collection), ids);
  }

  static Future<void> clearPending(
    SharedPreferences prefs,
    SyncCollection collection,
    Iterable<String> recordIds,
  ) async {
    final ids = readPending(prefs, collection)
      ..removeAll(recordIds.where((id) => id.isNotEmpty));
    await writeIds(prefs, pendingKey(collection), ids);
  }

  static int pendingCount(SharedPreferences prefs) {
    var count = 0;
    for (final collection in SyncCollection.values) {
      count += readPending(prefs, collection).length;
    }
    count += readIds(prefs, deletedWorkoutStorageKey).length;
    count += readIds(prefs, deletedSavedTimerStorageKey).length;
    count += readIds(prefs, deletedHistoryStorageKey).length;
    return count;
  }

  static DateTime? readLastSyncedAt(SharedPreferences prefs) {
    final value = prefs.getString(syncLastSyncedAtStorageKey);
    return value == null ? null : DateTime.tryParse(value);
  }

  static Future<void> markSynced(
    SharedPreferences prefs, {
    DateTime? at,
  }) async {
    await prefs.setString(
      syncLastSyncedAtStorageKey,
      (at ?? DateTime.now()).toUtc().toIso8601String(),
    );
    await prefs.remove(syncLastErrorStorageKey);
  }

  static String? readLastError(SharedPreferences prefs) {
    return prefs.getString(syncLastErrorStorageKey);
  }

  static Future<void> recordError(SharedPreferences prefs, Object error) async {
    final message = error.toString();
    await prefs.setString(
      syncLastErrorStorageKey,
      message.length > 500 ? message.substring(0, 500) : message,
    );
  }

  static Future<void> recordConflict(
    SharedPreferences prefs, {
    required SyncCollection collection,
    required String recordId,
    required SyncConflictSource chosenSource,
    required DateTime? localUpdatedAt,
    required DateTime? remoteUpdatedAt,
  }) async {
    final values = prefs.getStringList(syncConflictsStorageKey) ?? [];
    values.removeWhere((encoded) {
      try {
        final existing = jsonDecode(encoded);
        return existing is Map &&
            existing['collection'] == collection.name &&
            existing['recordId'] == recordId;
      } on Object catch (_) {
        return false;
      }
    });
    final conflict = <String, dynamic>{
      'collection': collection.name,
      'recordId': recordId,
      'chosenSource': chosenSource.name,
      if (localUpdatedAt != null)
        'localUpdatedAt': localUpdatedAt.toUtc().toIso8601String(),
      if (remoteUpdatedAt != null)
        'remoteUpdatedAt': remoteUpdatedAt.toUtc().toIso8601String(),
    };
    values.add(jsonEncode(conflict));
    if (values.length > _maxConflictRecords) {
      values.removeRange(0, values.length - _maxConflictRecords);
    }
    await prefs.setStringList(syncConflictsStorageKey, values);
  }

  static int conflictCount(SharedPreferences prefs) {
    return (prefs.getStringList(syncConflictsStorageKey) ?? const <String>[])
        .length;
  }

  static SyncStatusSnapshot snapshot(
    SharedPreferences prefs, {
    required bool backendAvailable,
    required bool syncing,
  }) {
    return SyncStatusSnapshot(
      backendAvailable: backendAvailable,
      syncing: syncing,
      lastError: readLastError(prefs),
      lastSyncedAt: readLastSyncedAt(prefs),
      pendingOperationCount: pendingCount(prefs),
      conflictCount: conflictCount(prefs),
    );
  }
}
