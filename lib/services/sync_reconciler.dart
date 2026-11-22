import 'dart:convert';

/// Pure timestamp and conflict policy shared by sync and its tests.
class SyncMergeConflict {
  final String recordId;
  final SyncMergeSource chosenSource;
  final DateTime? localUpdatedAt;
  final DateTime? remoteUpdatedAt;

  const SyncMergeConflict({
    required this.recordId,
    required this.chosenSource,
    required this.localUpdatedAt,
    required this.remoteUpdatedAt,
  });
}

enum SyncMergeSource { local, remote }

class SyncRecordMergeResult<T> {
  final List<T> records;
  final List<SyncMergeConflict> conflicts;

  const SyncRecordMergeResult({required this.records, required this.conflicts});
}

class SyncSettingsMergeResult {
  final Map<String, dynamic> values;
  final Map<String, DateTime> updatedAtByKey;
  final List<SyncMergeConflict> conflicts;

  const SyncSettingsMergeResult({
    required this.values,
    required this.updatedAtByKey,
    required this.conflicts,
  });
}

class SyncReconciler {
  static final DateTime legacyTimestamp = DateTime.fromMillisecondsSinceEpoch(
    0,
    isUtc: true,
  );

  const SyncReconciler._();

  /// Merges records by ID. Pending local writes win; otherwise the record with
  /// the newest timestamp wins, with local winning ties and legacy nulls.
  /// Output ordering and duplicate-ID selection are deterministic.
  static SyncRecordMergeResult<T> mergeRecords<T>({
    required Iterable<T> local,
    required Iterable<T> remote,
    required String Function(T record) idOf,
    required DateTime? Function(T record) updatedAtOf,
    required Map<String, dynamic> Function(T record) jsonOf,
    Set<String> pendingIds = const <String>{},
  }) {
    final localById = _indexDeterministically(local, idOf, updatedAtOf, jsonOf);
    final remoteById = _indexDeterministically(
      remote,
      idOf,
      updatedAtOf,
      jsonOf,
    );
    final result = <T>[];
    final conflicts = <SyncMergeConflict>[];
    final ids = {...localById.keys, ...remoteById.keys}.toList()..sort();

    for (final id in ids) {
      final localRecord = localById[id];
      final remoteRecord = remoteById[id];
      if (localRecord == null) {
        result.add(remoteRecord as T);
        continue;
      }
      if (remoteRecord == null) {
        result.add(localRecord);
        continue;
      }
      if (_sameJson(jsonOf(localRecord), jsonOf(remoteRecord))) {
        result.add(localRecord);
        continue;
      }

      final localUpdatedAt = updatedAtOf(localRecord);
      final remoteUpdatedAt = updatedAtOf(remoteRecord);
      final localWins =
          pendingIds.contains(id) ||
          !_timestamp(localUpdatedAt).isBefore(_timestamp(remoteUpdatedAt));
      result.add(localWins ? localRecord : remoteRecord);
      conflicts.add(
        SyncMergeConflict(
          recordId: id,
          chosenSource: localWins
              ? SyncMergeSource.local
              : SyncMergeSource.remote,
          localUpdatedAt: localUpdatedAt,
          remoteUpdatedAt: remoteUpdatedAt,
        ),
      );
    }

    return SyncRecordMergeResult(records: result, conflicts: conflicts);
  }

  static SyncSettingsMergeResult mergeSettings({
    required Map<String, dynamic> localValues,
    required Map<String, DateTime> localTimes,
    required Map<String, dynamic> remoteValues,
    required Map<String, DateTime> remoteTimes,
    Set<String> pendingKeys = const <String>{},
  }) {
    final values = <String, dynamic>{};
    final updatedAtByKey = <String, DateTime>{};
    final conflicts = <SyncMergeConflict>[];
    final keys = {...localValues.keys, ...remoteValues.keys}.toList()..sort();

    for (final key in keys) {
      final hasLocal = localValues.containsKey(key);
      final hasRemote = remoteValues.containsKey(key);
      if (!hasLocal && hasRemote) {
        values[key] = remoteValues[key];
        updatedAtByKey[key] = remoteTimes[key] ?? legacyTimestamp;
        continue;
      }
      if (hasLocal && !hasRemote) {
        values[key] = localValues[key];
        updatedAtByKey[key] = localTimes[key] ?? legacyTimestamp;
        continue;
      }
      if (!hasLocal || !hasRemote) continue;

      final localValue = localValues[key];
      final remoteValue = remoteValues[key];
      final localTime = localTimes[key] ?? legacyTimestamp;
      final remoteTime = remoteTimes[key] ?? legacyTimestamp;
      if (_sameJson(localValue, remoteValue)) {
        values[key] = localValue;
        updatedAtByKey[key] = localTime.isAfter(remoteTime)
            ? localTime
            : remoteTime;
        continue;
      }

      final localWins =
          pendingKeys.contains(key) || !localTime.isBefore(remoteTime);
      values[key] = localWins ? localValue : remoteValue;
      updatedAtByKey[key] = localWins ? localTime : remoteTime;
      conflicts.add(
        SyncMergeConflict(
          recordId: key,
          chosenSource: localWins
              ? SyncMergeSource.local
              : SyncMergeSource.remote,
          localUpdatedAt: localTimes[key],
          remoteUpdatedAt: remoteTimes[key],
        ),
      );
    }

    return SyncSettingsMergeResult(
      values: values,
      updatedAtByKey: updatedAtByKey,
      conflicts: conflicts,
    );
  }

  static Map<String, T> _indexDeterministically<T>(
    Iterable<T> records,
    String Function(T record) idOf,
    DateTime? Function(T record) updatedAtOf,
    Map<String, dynamic> Function(T record) jsonOf,
  ) {
    final result = <String, T>{};
    for (final record in records) {
      final id = idOf(record);
      final previous = result[id];
      if (previous == null ||
          _compareDuplicate(record, previous, updatedAtOf, jsonOf) < 0) {
        result[id] = record;
      }
    }
    return result;
  }

  static int _compareDuplicate<T>(
    T candidate,
    T existing,
    DateTime? Function(T record) updatedAtOf,
    Map<String, dynamic> Function(T record) jsonOf,
  ) {
    final dateOrder = _timestamp(
      updatedAtOf(candidate),
    ).compareTo(_timestamp(updatedAtOf(existing)));
    if (dateOrder != 0) return -dateOrder;
    return _canonicalJson(
      jsonOf(candidate),
    ).compareTo(_canonicalJson(jsonOf(existing)));
  }

  static DateTime _timestamp(DateTime? value) =>
      value?.toUtc() ?? legacyTimestamp;

  static String _canonicalJson(Object? value) =>
      jsonEncode(_canonicalize(value));

  static Object? _canonicalize(Object? value) {
    if (value is Map) {
      final result = <String, dynamic>{};
      final entries = value.entries.toList()
        ..sort(
          (left, right) => left.key.toString().compareTo(right.key.toString()),
        );
      for (final entry in entries) {
        result[entry.key.toString()] = _canonicalize(entry.value);
      }
      return result;
    }
    if (value is List) return value.map(_canonicalize).toList(growable: false);
    return value;
  }

  static bool _sameJson(Object? left, Object? right) {
    if (left is Map && right is Map) {
      if (left.length != right.length) return false;
      for (final key in left.keys) {
        if (!right.containsKey(key) || !_sameJson(left[key], right[key])) {
          return false;
        }
      }
      return true;
    }
    if (left is List && right is List) {
      if (left.length != right.length) return false;
      for (var index = 0; index < left.length; index++) {
        if (!_sameJson(left[index], right[index])) return false;
      }
      return true;
    }
    return left == right;
  }
}
