import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warrieck/models/exercise.dart';
import 'package:warrieck/models/saved_timer.dart';
import 'package:warrieck/models/workout.dart';
import 'package:warrieck/models/workout_history.dart';
import 'package:warrieck/providers/workout_provider.dart';
import 'package:warrieck/services/backup_service.dart';
import 'package:warrieck/services/sync_backend.dart';
import 'package:warrieck/services/sync_queue.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'serializes local writes and leaves pending state on cloud failure',
    () async {
      final backend = _FakeSyncBackend();
      final notifier = WorkoutNotifier(
        backend,
        autoLoad: false,
        clock: () => DateTime.utc(2025, 1, 1),
      );
      final workout = _workout('w1', 'local');

      await notifier.addWorkout(workout);

      final prefs = await SharedPreferences.getInstance();
      final saved = Workout.fromJson(
        jsonDecode(prefs.getStringList(workoutStorageKey)!.single),
      );
      expect(saved.name, 'local');
      expect(saved.updatedAt, DateTime.utc(2025));
      expect(SyncQueue.readPending(prefs, SyncCollection.workouts), {'w1'});
      expect(backend.savedRecords.map((record) => record.name), ['local']);
      notifier.dispose();
    },
  );

  test('does not clear a newer write queued during remote save', () async {
    final backend = _FakeSyncBackend()..blockSaves = true;
    final notifier = WorkoutNotifier(
      backend,
      autoLoad: false,
      clock: () => DateTime.utc(2025, 1, 1),
    );
    final first = notifier.addWorkout(_workout('w1', 'first'));
    await backend.saveStarted.future;

    await notifier.updateWorkout(_workout('w1', 'second'));
    backend.releaseSave.complete();
    await first;

    final prefs = await SharedPreferences.getInstance();
    final saved = Workout.fromJson(
      jsonDecode(prefs.getStringList(workoutStorageKey)!.single),
    );
    expect(saved.name, 'second');
    expect(SyncQueue.readPending(prefs, SyncCollection.workouts), {'w1'});
    expect(backend.savedRecords.map((record) => record.name), [
      'first',
      'second',
    ]);
    notifier.dispose();
  });

  test(
    'keeps a failed deletion tombstone and clears it on local recreation',
    () async {
      final backend = _FakeSyncBackend();
      final notifier = WorkoutNotifier(backend, autoLoad: false);
      await notifier.addWorkout(_workout('w1', 'original'));

      await notifier.deleteWorkout('w1');
      var prefs = await SharedPreferences.getInstance();
      expect(SyncQueue.readIds(prefs, deletedWorkoutStorageKey), {'w1'});
      expect(SyncQueue.readPending(prefs, SyncCollection.workouts), {'w1'});

      await notifier.addWorkout(_workout('w1', 'restored'));
      prefs = await SharedPreferences.getInstance();
      expect(SyncQueue.readIds(prefs, deletedWorkoutStorageKey), isEmpty);
      expect(SyncQueue.readPending(prefs, SyncCollection.workouts), {'w1'});
      expect(backend.savedRecords.last.name, 'restored');
      notifier.dispose();
    },
  );
}

Workout _workout(String id, String name) => Workout(
  id: id,
  name: name,
  description: '',
  type: WorkoutType.forTime,
  exercises: [
    Exercise(
      id: 'exercise-1',
      name: 'Squat',
      description: '',
      reps: 10,
      sets: 1,
    ),
  ],
  duration: 0,
  rounds: 1,
);

class _FakeSyncBackend implements SyncBackend {
  bool blockSaves = false;
  int _saveCount = 0;
  final List<Workout> savedRecords = [];
  final Completer<void> saveStarted = Completer<void>();
  final Completer<void> releaseSave = Completer<void>();
  Future<void> _tail = Future<void>.value();

  @override
  bool get isAvailable => false;

  @override
  Future<bool> initialize() async => false;

  @override
  Future<T> runLocalMutation<T>(Future<T> Function() mutation) {
    final result = _tail.then((_) => mutation());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  @override
  Future<bool> syncLocalData() async => false;

  @override
  Future<Map<String, dynamic>?> fetchSettings() async => null;

  @override
  Future<bool> synchronizeSettings({SharedPreferences? preferences}) async =>
      false;

  @override
  Future<bool> persistLocalSettings(
    Map<String, dynamic> values, {
    SharedPreferences? preferences,
    DateTime? updatedAt,
  }) async => false;

  @override
  Future<List<Workout>?> fetchWorkouts() async => null;

  @override
  Future<List<SavedTimer>?> fetchSavedTimers() async => null;

  @override
  Future<List<WorkoutHistory>?> fetchWorkoutHistory() async => null;

  @override
  Future<bool> saveWorkout(Workout workout) async {
    savedRecords.add(workout);
    _saveCount++;
    if (blockSaves && _saveCount == 1) {
      if (!saveStarted.isCompleted) saveStarted.complete();
      await releaseSave.future;
    }
    return false;
  }

  @override
  Future<bool> saveWorkouts(Iterable<Workout> workouts) async => false;

  @override
  Future<bool> saveSavedTimer(SavedTimer timer) async => false;

  @override
  Future<bool> saveSavedTimers(Iterable<SavedTimer> timers) async => false;

  @override
  Future<bool> saveWorkoutHistory(WorkoutHistory entry) async => false;

  @override
  Future<bool> saveWorkoutHistoryEntries(
    Iterable<WorkoutHistory> entries,
  ) async => false;

  @override
  Future<bool> deleteWorkout(String id) async => false;

  @override
  Future<bool> deleteWorkouts(Iterable<String> ids) async => false;

  @override
  Future<bool> deleteSavedTimer(String id) async => false;

  @override
  Future<bool> deleteSavedTimers(Iterable<String> ids) async => false;

  @override
  Future<bool> deleteWorkoutHistory(String id) async => false;

  @override
  Future<bool> deleteWorkoutHistoryEntries(Iterable<String> ids) async => false;
}
