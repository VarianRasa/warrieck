import 'package:shared_preferences/shared_preferences.dart';

import '../models/saved_timer.dart';
import '../models/workout.dart';
import '../models/workout_history.dart';

/// Persistence boundary for optional cloud synchronization.
abstract interface class SyncBackend {
  Future<T> runLocalMutation<T>(Future<T> Function() mutation);
  bool get isAvailable;
  Future<bool> initialize();
  Future<bool> syncLocalData();
  Future<Map<String, dynamic>?> fetchSettings();
  Future<bool> synchronizeSettings({SharedPreferences? preferences});
  Future<bool> persistLocalSettings(
    Map<String, dynamic> values, {
    SharedPreferences? preferences,
    DateTime? updatedAt,
  });
  Future<List<Workout>?> fetchWorkouts();
  Future<List<SavedTimer>?> fetchSavedTimers();
  Future<List<WorkoutHistory>?> fetchWorkoutHistory();
  Future<bool> saveWorkout(Workout workout);
  Future<bool> saveWorkouts(Iterable<Workout> workouts);
  Future<bool> saveSavedTimer(SavedTimer timer);
  Future<bool> saveSavedTimers(Iterable<SavedTimer> timers);
  Future<bool> saveWorkoutHistory(WorkoutHistory entry);
  Future<bool> saveWorkoutHistoryEntries(Iterable<WorkoutHistory> entries);
  Future<bool> deleteWorkout(String id);
  Future<bool> deleteWorkouts(Iterable<String> ids);
  Future<bool> deleteSavedTimer(String id);
  Future<bool> deleteSavedTimers(Iterable<String> ids);
  Future<bool> deleteWorkoutHistory(String id);
  Future<bool> deleteWorkoutHistoryEntries(Iterable<String> ids);
}
