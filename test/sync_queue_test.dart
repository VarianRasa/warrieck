import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warrieck/services/backup_service.dart';
import 'package:warrieck/services/sync_queue.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('tracks pending saves and deletions without duplicate IDs', () async {
    final prefs = await SharedPreferences.getInstance();

    await SyncQueue.markPending(prefs, SyncCollection.workouts, 'workout-2');
    await SyncQueue.markPending(prefs, SyncCollection.workouts, 'workout-1');
    await SyncQueue.markPending(prefs, SyncCollection.workouts, 'workout-1');
    await SyncQueue.writeIds(prefs, deletedWorkoutStorageKey, {'workout-3'});

    expect(SyncQueue.readPending(prefs, SyncCollection.workouts), {
      'workout-1',
      'workout-2',
    });
    expect(SyncQueue.pendingCount(prefs), 3);
  });

  test('records bounded conflict metadata for later inspection', () async {
    final prefs = await SharedPreferences.getInstance();

    await SyncQueue.recordConflict(
      prefs,
      collection: SyncCollection.workouts,
      recordId: 'workout-1',
      chosenSource: SyncConflictSource.local,
      localUpdatedAt: DateTime.utc(2025, 1, 2),
      remoteUpdatedAt: DateTime.utc(2025, 1, 1),
    );

    final conflicts = prefs.getStringList(syncConflictsStorageKey)!;
    expect(conflicts, hasLength(1));
    expect(jsonDecode(conflicts.single), {
      'collection': 'workouts',
      'recordId': 'workout-1',
      'chosenSource': 'local',
      'localUpdatedAt': '2025-01-02T00:00:00.000Z',
      'remoteUpdatedAt': '2025-01-01T00:00:00.000Z',
    });
  });

  test('tracks settings as an independent pending collection', () async {
    final prefs = await SharedPreferences.getInstance();

    await SyncQueue.markPending(prefs, SyncCollection.settings, 'dark_mode');

    expect(SyncQueue.readPending(prefs, SyncCollection.settings), {
      'dark_mode',
    });
    expect(SyncQueue.pendingCount(prefs), 1);
  });
}
