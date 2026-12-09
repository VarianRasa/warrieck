import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/workout_history.dart';
import '../services/backend_service.dart';
import '../services/sync_backend.dart';
import '../services/sync_reconciler.dart';
import '../services/sync_queue.dart';

const String _historyKey = 'workout_history';
const String _deletedHistoryKey = 'deleted_workout_history';

/// Raw history records that failed to parse, preserved verbatim (see the
/// matching quarantine in `workout_provider.dart`) so a single corrupt entry
/// is never silently overwritten and lost on load.
const String quarantinedHistoryKey = 'workout_history_corrupt_v1';

final workoutHistoryProvider =
    StateNotifierProvider<
      WorkoutHistoryNotifier,
      AsyncValue<List<WorkoutHistory>>
    >((ref) {
      return WorkoutHistoryNotifier(ref.read(syncBackendProvider));
    });

class WorkoutHistoryNotifier
    extends StateNotifier<AsyncValue<List<WorkoutHistory>>> {
  WorkoutHistoryNotifier(
    this._backend, {
    DateTime Function()? clock,
    bool autoLoad = true,
  }) : _clock = clock ?? DateTime.now,
       super(const AsyncValue.loading()) {
    if (autoLoad) loadHistory();
  }

  final SyncBackend _backend;
  final DateTime Function() _clock;

  Future<void> loadHistory() async {
    try {
      state = const AsyncValue.loading();
      final prefs = await SharedPreferences.getInstance();
      final localHistory = _readLocalHistory(prefs)
          .map(
            (entry) => entry.updatedAt == null
                ? entry.copyWith(updatedAt: SyncReconciler.legacyTimestamp)
                : entry,
          )
          .toList();
      final deletedIds = SyncQueue.readIds(prefs, _deletedHistoryKey);
      final visibleLocal =
          localHistory.where((entry) => !deletedIds.contains(entry.id)).toList()
            ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
      state = AsyncValue.data(visibleLocal);
      await _saveHistory(visibleLocal, prefs: prefs);
    } catch (error, stackTrace) {
      debugPrint('Error loading workout history: $error');
      state = AsyncValue.error(error, stackTrace);
    }
  }

  bool _recordIsCurrent(
    String id,
    Map<String, dynamic> expected,
    SharedPreferences prefs,
  ) {
    final record = _readLocalHistory(prefs).where((item) => item.id == id);
    if (record.isEmpty) return false;
    return jsonEncode(record.first.toJson()) == jsonEncode(expected);
  }

  List<WorkoutHistory> _readLocalHistory(SharedPreferences prefs) {
    final historyJson = prefs.getStringList(_historyKey) ?? [];
    final corrupt = <String>[];
    final parsed = historyJson
        .map((json) {
          try {
            return WorkoutHistory.fromJson(jsonDecode(json));
          } catch (error) {
            debugPrint('Error parsing workout history: $error');
            corrupt.add(json);
            return null;
          }
        })
        .whereType<WorkoutHistory>()
        .toList();
    if (corrupt.isNotEmpty) _quarantineCorrupt(prefs, corrupt);
    return parsed;
  }

  void _quarantineCorrupt(SharedPreferences prefs, List<String> corrupt) {
    final existing = prefs.getStringList(quarantinedHistoryKey) ?? const [];
    final merged = <String>{...existing, ...corrupt};
    if (merged.length != existing.length) {
      unawaited(prefs.setStringList(quarantinedHistoryKey, merged.toList()));
    }
  }

  Future<void> _saveHistory(
    List<WorkoutHistory> history, {
    SharedPreferences? prefs,
  }) async {
    final preferences = prefs ?? await SharedPreferences.getInstance();
    final historyJson = history
        .map((entry) => jsonEncode(entry.toJson()))
        .toList();
    if (!await preferences.setStringList(_historyKey, historyJson)) {
      throw StateError('Could not persist workout history locally.');
    }
  }

  Future<void> addHistoryEntry(WorkoutHistory entry) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      entry = entry.copyWith(updatedAt: _clock().toUtc());
      await _backend.runLocalMutation(() async {
        final deletedIds = SyncQueue.readIds(prefs, _deletedHistoryKey)
          ..remove(entry.id);
        await SyncQueue.writeIds(prefs, _deletedHistoryKey, deletedIds);
        final updatedHistory = [
          ..._readLocalHistory(
            prefs,
          ).where((existing) => existing.id != entry.id),
          entry,
        ];
        updatedHistory.sort((a, b) => b.completedAt.compareTo(a.completedAt));
        state = AsyncValue.data(updatedHistory);
        await _saveHistory(updatedHistory, prefs: prefs);
        await SyncQueue.markPending(prefs, SyncCollection.history, entry.id);
      });
      if (await _backend.saveWorkoutHistory(entry)) {
        await _backend.runLocalMutation(() async {
          if (_recordIsCurrent(entry.id, entry.toJson(), prefs)) {
            await SyncQueue.clearPending(prefs, SyncCollection.history, [
              entry.id,
            ]);
            await SyncQueue.markSynced(prefs);
          }
        });
      } else {
        await SyncQueue.recordError(
          prefs,
          'Workout history sync is queued until Firebase is available.',
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Error adding workout history: $error');
      if (!state.hasValue) state = AsyncValue.error(error, stackTrace);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<void> deleteHistoryEntry(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _backend.runLocalMutation(() async {
        final deletedIds = SyncQueue.readIds(prefs, _deletedHistoryKey)
          ..add(id);
        await SyncQueue.writeIds(prefs, _deletedHistoryKey, deletedIds);
        await SyncQueue.markPending(prefs, SyncCollection.history, id);
        final updatedHistory = _readLocalHistory(
          prefs,
        ).where((entry) => entry.id != id).toList();
        state = AsyncValue.data(updatedHistory);
        await _saveHistory(updatedHistory, prefs: prefs);
      });
      if (await _backend.deleteWorkoutHistory(id)) {
        await _backend.runLocalMutation(() async {
          if (!SyncQueue.readIds(prefs, _deletedHistoryKey).contains(id)) {
            return;
          }
          final deletedIds = SyncQueue.readIds(prefs, _deletedHistoryKey)
            ..remove(id);
          await SyncQueue.writeIds(prefs, _deletedHistoryKey, deletedIds);
          await SyncQueue.clearPending(prefs, SyncCollection.history, [id]);
          await SyncQueue.markSynced(prefs);
        });
      } else {
        await SyncQueue.recordError(
          prefs,
          'Workout history deletion is queued until Firebase is available.',
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Error deleting workout history: $error');
      if (!state.hasValue) state = AsyncValue.error(error, stackTrace);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<void> clearAllHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final deletedIds = await _backend.runLocalMutation(() async {
        final ids = SyncQueue.readIds(prefs, _deletedHistoryKey)
          ..addAll(_readLocalHistory(prefs).map((entry) => entry.id));
        await SyncQueue.writeIds(prefs, _deletedHistoryKey, ids);
        for (final id in ids) {
          await SyncQueue.markPending(prefs, SyncCollection.history, id);
        }
        state = const AsyncValue.data([]);
        await _saveHistory([], prefs: prefs);
        return ids;
      });
      if (await _backend.deleteWorkoutHistoryEntries(deletedIds)) {
        await _backend.runLocalMutation(() async {
          final currentDeleted = SyncQueue.readIds(prefs, _deletedHistoryKey);
          final processed = deletedIds.intersection(currentDeleted);
          currentDeleted.removeAll(processed);
          await SyncQueue.writeIds(prefs, _deletedHistoryKey, currentDeleted);
          await SyncQueue.clearPending(
            prefs,
            SyncCollection.history,
            processed,
          );
          await SyncQueue.markSynced(prefs);
        });
      } else {
        await SyncQueue.recordError(
          prefs,
          'Workout history deletion is queued until Firebase is available.',
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Error clearing workout history: $error');
      if (!state.hasValue) state = AsyncValue.error(error, stackTrace);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}
