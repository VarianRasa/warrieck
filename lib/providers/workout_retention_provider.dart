import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/workout_preferences_service.dart';

class WorkoutRetentionState {
  final Set<String> favoriteIds;
  final List<String> recentIds;
  final bool isLoaded;

  const WorkoutRetentionState({
    this.favoriteIds = const <String>{},
    this.recentIds = const <String>[],
    this.isLoaded = false,
  });

  WorkoutRetentionState copyWith({
    Set<String>? favoriteIds,
    List<String>? recentIds,
    bool? isLoaded,
  }) {
    return WorkoutRetentionState(
      favoriteIds: favoriteIds ?? this.favoriteIds,
      recentIds: recentIds ?? this.recentIds,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

class WorkoutRetentionNotifier extends StateNotifier<WorkoutRetentionState> {
  WorkoutRetentionNotifier() : super(const WorkoutRetentionState()) {
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final favorites = await WorkoutPreferencesService.readFavorites(prefs);
    final recent = await WorkoutPreferencesService.readRecent(prefs);
    state = WorkoutRetentionState(
      favoriteIds: favorites,
      recentIds: recent,
      isLoaded: true,
    );
  }

  Future<void> toggleFavorite(String workoutId) async {
    final prefs = await SharedPreferences.getInstance();
    final favorites = await WorkoutPreferencesService.toggleFavorite(
      prefs,
      workoutId,
    );
    state = state.copyWith(favoriteIds: favorites, isLoaded: true);
  }

  Future<void> recordRecent(String workoutId) async {
    final prefs = await SharedPreferences.getInstance();
    final recent = await WorkoutPreferencesService.recordRecent(
      prefs,
      workoutId,
    );
    state = state.copyWith(recentIds: recent, isLoaded: true);
  }

  Future<void> removeWorkout(String workoutId) async {
    final prefs = await SharedPreferences.getInstance();
    await WorkoutPreferencesService.removeWorkout(prefs, workoutId);
    state = state.copyWith(
      favoriteIds: {...state.favoriteIds}..remove(workoutId),
      recentIds: state.recentIds.where((id) => id != workoutId).toList(),
      isLoaded: true,
    );
  }
}

final workoutRetentionProvider =
    StateNotifierProvider<WorkoutRetentionNotifier, WorkoutRetentionState>(
      (ref) => WorkoutRetentionNotifier(),
    );
