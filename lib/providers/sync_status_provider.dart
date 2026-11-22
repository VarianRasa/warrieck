import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/backend_service.dart';
import '../services/sync_backend.dart';
import '../services/sync_queue.dart';

final syncStatusProvider =
    StateNotifierProvider<SyncStatusNotifier, SyncStatusSnapshot>((ref) {
      return SyncStatusNotifier(ref.read(syncBackendProvider));
    });

class SyncStatusNotifier extends StateNotifier<SyncStatusSnapshot> {
  SyncStatusNotifier(this._backend, {bool autoRefresh = true})
    : super(
        const SyncStatusSnapshot(
          backendAvailable: false,
          syncing: false,
          lastError: null,
          lastSyncedAt: null,
          pendingOperationCount: 0,
          conflictCount: 0,
        ),
      ) {
    if (autoRefresh) unawaited(refresh());
  }

  final SyncBackend _backend;

  Future<void> refresh() async {
    final prefs = await SharedPreferences.getInstance();
    state = SyncQueue.snapshot(
      prefs,
      backendAvailable: _backend.isAvailable,
      syncing: false,
    );
  }

  Future<bool> syncNow() async {
    final prefs = await SharedPreferences.getInstance();
    state = SyncQueue.snapshot(
      prefs,
      backendAvailable: _backend.isAvailable,
      syncing: true,
    );

    try {
      final available = await _backend.initialize();
      if (!available) {
        await SyncQueue.recordError(
          prefs,
          'Firebase is unavailable; local data remains active.',
        );
        state = SyncQueue.snapshot(
          prefs,
          backendAvailable: false,
          syncing: false,
        );
        return false;
      }

      final synced = await _backend.syncLocalData();
      if (!synced) {
        await SyncQueue.recordError(prefs, 'Sync did not complete.');
        state = SyncQueue.snapshot(
          prefs,
          backendAvailable: _backend.isAvailable,
          syncing: false,
        );
        return false;
      }

      await SyncQueue.markSynced(prefs);
      state = SyncQueue.snapshot(prefs, backendAvailable: true, syncing: false);
      return true;
    } on Object catch (error) {
      await SyncQueue.recordError(prefs, error);
      state = SyncQueue.snapshot(
        prefs,
        backendAvailable: _backend.isAvailable,
        syncing: false,
      );
      return false;
    }
  }
}
