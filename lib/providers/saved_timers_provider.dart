import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/saved_timer.dart';
import '../services/backend_service.dart';
import '../services/sync_backend.dart';
import '../services/sync_reconciler.dart';
import '../services/sync_queue.dart';

const String _deletedSavedTimersKey = 'deleted_saved_timers';

class SavedTimersNotifier extends StateNotifier<List<SavedTimer>> {
  SavedTimersNotifier(
    this._backend, {
    bool autoLoad = true,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super([]) {
    if (autoLoad) loadSavedTimers();
  }

  static const String _storageKey = 'saved_timers';
  final SyncBackend _backend;
  final DateTime Function() _clock;

  Future<void> loadSavedTimers() async {
    final prefs = await SharedPreferences.getInstance();
    final localTimers = _readLocalTimers(prefs)
        .map(
          (timer) => timer.updatedAt == null
              ? timer.copyWith(updatedAt: SyncReconciler.legacyTimestamp)
              : timer,
        )
        .toList();
    final deletedIds = SyncQueue.readIds(prefs, _deletedSavedTimersKey);
    final visibleLocal = localTimers
        .where((timer) => !deletedIds.contains(timer.id))
        .toList();
    state = visibleLocal;
    await _saveLocalTimers(visibleLocal, prefs);
  }

  bool _recordIsCurrent(
    String id,
    Map<String, dynamic> expected,
    SharedPreferences prefs,
  ) {
    final record = _readLocalTimers(prefs).where((item) => item.id == id);
    if (record.isEmpty) return false;
    return jsonEncode(record.first.toJson()) == jsonEncode(expected);
  }

  List<SavedTimer> _readLocalTimers(SharedPreferences prefs) {
    final savedTimersJson = prefs.getStringList(_storageKey) ?? [];
    return savedTimersJson
        .map((json) {
          try {
            return SavedTimer.fromJson(jsonDecode(json));
          } catch (_) {
            return null;
          }
        })
        .whereType<SavedTimer>()
        .toList();
  }

  Future<void> _saveLocalTimers(
    List<SavedTimer> timers,
    SharedPreferences prefs,
  ) async {
    final timersJson = timers
        .map((timer) => jsonEncode(timer.toJson()))
        .toList();
    if (!await prefs.setStringList(_storageKey, timersJson)) {
      throw StateError('Could not persist saved timers locally.');
    }
  }

  Future<void> saveTimer(SavedTimer timer) async {
    final prefs = await SharedPreferences.getInstance();
    timer = timer.copyWith(updatedAt: _clock().toUtc());
    await _backend.runLocalMutation(() async {
      final deletedIds = SyncQueue.readIds(prefs, _deletedSavedTimersKey)
        ..remove(timer.id);
      await SyncQueue.writeIds(prefs, _deletedSavedTimersKey, deletedIds);
      final updatedTimers = [
        ..._readLocalTimers(prefs).where((item) => item.id != timer.id),
        timer,
      ];
      await _saveLocalTimers(updatedTimers, prefs);
      state = updatedTimers;
      await SyncQueue.markPending(prefs, SyncCollection.savedTimers, timer.id);
    });
    if (await _backend.saveSavedTimer(timer)) {
      await _backend.runLocalMutation(() async {
        if (_recordIsCurrent(timer.id, timer.toJson(), prefs)) {
          await SyncQueue.clearPending(prefs, SyncCollection.savedTimers, [
            timer.id,
          ]);
          await SyncQueue.markSynced(prefs);
        }
      });
    } else {
      await SyncQueue.recordError(
        prefs,
        'Saved timer sync is queued until Firebase is available.',
      );
    }
  }

  Future<void> updateTimer(SavedTimer updatedTimer) async {
    final prefs = await SharedPreferences.getInstance();
    updatedTimer = updatedTimer.copyWith(updatedAt: _clock().toUtc());
    await _backend.runLocalMutation(() async {
      final deletedIds = SyncQueue.readIds(prefs, _deletedSavedTimersKey)
        ..remove(updatedTimer.id);
      await SyncQueue.writeIds(prefs, _deletedSavedTimersKey, deletedIds);
      final timers = [
        ..._readLocalTimers(
          prefs,
        ).where((timer) => timer.id != updatedTimer.id),
        updatedTimer,
      ];
      await _saveLocalTimers(timers, prefs);
      state = timers;
      await SyncQueue.markPending(
        prefs,
        SyncCollection.savedTimers,
        updatedTimer.id,
      );
    });
    if (await _backend.saveSavedTimer(updatedTimer)) {
      await _backend.runLocalMutation(() async {
        if (_recordIsCurrent(updatedTimer.id, updatedTimer.toJson(), prefs)) {
          await SyncQueue.clearPending(prefs, SyncCollection.savedTimers, [
            updatedTimer.id,
          ]);
          await SyncQueue.markSynced(prefs);
        }
      });
    } else {
      await SyncQueue.recordError(
        prefs,
        'Saved timer sync is queued until Firebase is available.',
      );
    }
  }

  Future<void> deleteTimer(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await _backend.runLocalMutation(() async {
      final deletedIds = SyncQueue.readIds(prefs, _deletedSavedTimersKey)
        ..add(id);
      await SyncQueue.writeIds(prefs, _deletedSavedTimersKey, deletedIds);
      await SyncQueue.markPending(prefs, SyncCollection.savedTimers, id);
      final updatedTimers = _readLocalTimers(
        prefs,
      ).where((timer) => timer.id != id).toList();
      await _saveLocalTimers(updatedTimers, prefs);
      state = updatedTimers;
    });
    if (await _backend.deleteSavedTimer(id)) {
      await _backend.runLocalMutation(() async {
        if (!SyncQueue.readIds(prefs, _deletedSavedTimersKey).contains(id)) {
          return;
        }
        final deletedIds = SyncQueue.readIds(prefs, _deletedSavedTimersKey)
          ..remove(id);
        await SyncQueue.writeIds(prefs, _deletedSavedTimersKey, deletedIds);
        await SyncQueue.clearPending(prefs, SyncCollection.savedTimers, [id]);
        await SyncQueue.markSynced(prefs);
      });
    } else {
      await SyncQueue.recordError(
        prefs,
        'Saved timer deletion is queued until Firebase is available.',
      );
    }
  }

  List<SavedTimer> getTimersByType(String type) {
    return state.where((timer) => timer.type == type).toList();
  }
}

final savedTimersProvider =
    StateNotifierProvider<SavedTimersNotifier, List<SavedTimer>>((ref) {
      return SavedTimersNotifier(ref.read(syncBackendProvider));
    });
