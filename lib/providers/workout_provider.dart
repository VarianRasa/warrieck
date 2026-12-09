import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/workout.dart';
import '../models/exercise.dart';
import '../models/workout_validation.dart';
import '../services/backend_service.dart';
import '../services/sync_backend.dart';
import '../services/sync_queue.dart';
import 'workout_retention_provider.dart';

const String _workoutsKey = 'workouts';
const String _deletedWorkoutsKey = 'deleted_workouts';

/// Raw records that failed to parse. They are preserved verbatim instead of
/// being silently overwritten on the next load/save, so a corrupt entry can
/// be inspected or recovered rather than vanishing without a trace.
const String quarantinedWorkoutsKey = 'workouts_corrupt_v1';

final workoutProvider =
    StateNotifierProvider<WorkoutNotifier, AsyncValue<List<Workout>>>((ref) {
      return WorkoutNotifier(
        ref.read(syncBackendProvider),
        retention: ref.read(workoutRetentionProvider.notifier),
      );
    });

class WorkoutNotifier extends StateNotifier<AsyncValue<List<Workout>>> {
  WorkoutNotifier(
    this._backend, {
    WorkoutRetentionNotifier? retention,
    bool autoLoad = true,
    DateTime Function()? clock,
  }) : _retention = retention,
       _clock = clock ?? DateTime.now,
       super(const AsyncValue.loading()) {
    if (autoLoad) loadWorkouts();
  }

  final SyncBackend _backend;
  final WorkoutRetentionNotifier? _retention;
  final DateTime Function() _clock;

  Future<void> loadWorkouts() async {
    try {
      state = const AsyncValue.loading();
      final prefs = await SharedPreferences.getInstance();
      final localWorkouts = _readLocalWorkouts(prefs);
      final deletedIds = SyncQueue.readIds(prefs, _deletedWorkoutsKey);
      final visibleLocal = localWorkouts
          .where((workout) => !deletedIds.contains(workout.id))
          .toList();
      state = AsyncValue.data(visibleLocal);
      await _saveWorkouts(visibleLocal, prefs: prefs);
    } catch (error, stackTrace) {
      debugPrint('Error loading workouts: $error');
      state = AsyncValue.error(error, stackTrace);
    }
  }

  bool _recordIsCurrent(
    String id,
    Map<String, dynamic> expected,
    SharedPreferences prefs,
  ) {
    final record = _readLocalWorkouts(prefs).where((item) => item.id == id);
    if (record.isEmpty) return false;
    return jsonEncode(record.first.toJson()) == jsonEncode(expected);
  }

  List<Workout> _readLocalWorkouts(SharedPreferences prefs) {
    final workoutsJson = prefs.getStringList(_workoutsKey) ?? [];
    final corrupt = <String>[];
    final parsed = workoutsJson
        .map((json) {
          try {
            return Workout.fromJson(jsonDecode(json));
          } catch (error) {
            debugPrint('Error parsing workout: $error');
            corrupt.add(json);
            return null;
          }
        })
        .whereType<Workout>()
        .toList();
    if (corrupt.isNotEmpty) _quarantineCorrupt(prefs, corrupt);
    return parsed;
  }

  void _quarantineCorrupt(SharedPreferences prefs, List<String> corrupt) {
    final existing = prefs.getStringList(quarantinedWorkoutsKey) ?? const [];
    final merged = <String>{...existing, ...corrupt};
    if (merged.length != existing.length) {
      unawaited(prefs.setStringList(quarantinedWorkoutsKey, merged.toList()));
    }
  }

  Future<void> _saveWorkouts(
    List<Workout> workouts, {
    SharedPreferences? prefs,
  }) async {
    final preferences = prefs ?? await SharedPreferences.getInstance();
    final workoutsJson = workouts
        .map((workout) => jsonEncode(workout.toJson()))
        .toList();
    if (!await preferences.setStringList(_workoutsKey, workoutsJson)) {
      throw StateError('Could not persist workouts locally.');
    }
  }

  Future<void> addWorkout(Workout workout) => _upsertWorkout(workout, 'add');

  Future<void> updateWorkout(Workout workout) =>
      _upsertWorkout(workout, 'update');

  Future<void> _upsertWorkout(Workout workout, String operation) async {
    try {
      WorkoutValidator.validateWorkout(workout);
      final prefs = await SharedPreferences.getInstance();
      final record = workout.copyWith(updatedAt: _clock().toUtc());
      await _backend.runLocalMutation(() async {
        final deletedIds = SyncQueue.readIds(prefs, _deletedWorkoutsKey)
          ..remove(record.id);
        await SyncQueue.writeIds(prefs, _deletedWorkoutsKey, deletedIds);
        final current = _readLocalWorkouts(prefs);
        final existingIndex = current.indexWhere(
          (item) => item.id == record.id,
        );
        final updated = [...current];
        if (existingIndex >= 0) {
          // Editing a workout must not move it to the end of the library.
          updated[existingIndex] = record;
        } else {
          updated.add(record);
        }
        await _saveWorkouts(updated, prefs: prefs);
        state = AsyncValue.data(updated);
        await SyncQueue.markPending(prefs, SyncCollection.workouts, record.id);
      });
      if (await _backend.saveWorkout(record)) {
        await _backend.runLocalMutation(() async {
          if (_recordIsCurrent(record.id, record.toJson(), prefs)) {
            await SyncQueue.clearPending(prefs, SyncCollection.workouts, [
              record.id,
            ]);
            await SyncQueue.markSynced(prefs);
          }
        });
      } else {
        await SyncQueue.recordError(
          prefs,
          'Workout sync is queued until Firebase is available.',
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Error $operation workout: $error');
      if (!state.hasValue) state = AsyncValue.error(error, stackTrace);
      // Surface the failure to the caller instead of letting a form pop
      // as though the workout had been saved.
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<void> duplicateWorkout(String id) async {
    final workouts = state.valueOrNull ?? const <Workout>[];
    Workout? source;
    for (final workout in workouts) {
      if (workout.id == id) {
        source = workout;
        break;
      }
    }
    if (source == null) return;

    final duplicate = source.copyWith(
      id: const Uuid().v4(),
      name: '${source.name} Copy',
      exercises: source.exercises
          .map((exercise) => exercise.copyWith(id: const Uuid().v4()))
          .toList(growable: false),
    );
    await addWorkout(duplicate);
  }

  Future<void> deleteWorkout(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _backend.runLocalMutation(() async {
        final deletedIds = SyncQueue.readIds(prefs, _deletedWorkoutsKey)
          ..add(id);
        await SyncQueue.writeIds(prefs, _deletedWorkoutsKey, deletedIds);
        await SyncQueue.markPending(prefs, SyncCollection.workouts, id);
        final current = _readLocalWorkouts(prefs);
        final updatedWorkouts = current
            .where((workout) => workout.id != id)
            .toList();
        state = AsyncValue.data(updatedWorkouts);
        await _saveWorkouts(updatedWorkouts, prefs: prefs);
      });
      await _retention?.removeWorkout(id);
      if (await _backend.deleteWorkout(id)) {
        await _backend.runLocalMutation(() async {
          if (!SyncQueue.readIds(prefs, _deletedWorkoutsKey).contains(id)) {
            return;
          }
          final deletedIds = SyncQueue.readIds(prefs, _deletedWorkoutsKey)
            ..remove(id);
          await SyncQueue.writeIds(prefs, _deletedWorkoutsKey, deletedIds);
          await SyncQueue.clearPending(prefs, SyncCollection.workouts, [id]);
          await SyncQueue.markSynced(prefs);
        });
      } else {
        await SyncQueue.recordError(
          prefs,
          'Workout deletion is queued until Firebase is available.',
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Error deleting workout: $error');
      if (!state.hasValue) state = AsyncValue.error(error, stackTrace);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<Workout> createWorkout({
    required String name,
    required String description,
    required WorkoutType type,
    required List<Exercise> exercises,
    required int duration,
    int rounds = 1,
    int workTime = 20,
    int restTime = 10,
    int intervalTime = 60,
  }) async {
    final workout = Workout(
      id: const Uuid().v4(),
      name: name,
      description: description,
      type: type,
      exercises: exercises,
      duration: duration,
      rounds: rounds,
      workTime: workTime,
      restTime: restTime,
      intervalTime: intervalTime,
      updatedAt: _clock().toUtc(),
    );
    await addWorkout(workout);
    return workout;
  }

  Exercise createExercise({
    required String name,
    required String description,
    int reps = 0,
    int sets = 1,
    int duration = 0,
    bool isTimed = false,
  }) {
    return Exercise(
      id: const Uuid().v4(),
      name: name,
      description: description,
      reps: reps,
      sets: sets,
      duration: duration,
      isTimed: isTimed,
    );
  }
}
