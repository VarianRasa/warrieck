import '../models/workout.dart';

enum WorkoutListFilter { all, favorites, recent }

List<Workout> filterWorkouts({
  required List<Workout> workouts,
  required String query,
  required WorkoutListFilter filter,
  required Set<String> favoriteIds,
  required List<String> recentIds,
}) {
  final normalizedQuery = query.trim().toLowerCase();
  final matchingWorkouts = switch (filter) {
    WorkoutListFilter.all => workouts,
    WorkoutListFilter.favorites =>
      workouts
          .where((workout) => favoriteIds.contains(workout.id))
          .toList(growable: false),
    WorkoutListFilter.recent => _recentWorkouts(workouts, recentIds),
  };

  if (normalizedQuery.isEmpty) return matchingWorkouts;

  return matchingWorkouts
      .where((workout) {
        return workout.name.toLowerCase().contains(normalizedQuery) ||
            workout.description.toLowerCase().contains(normalizedQuery) ||
            workout.category.name.toLowerCase().contains(normalizedQuery) ||
            workout.type.name.toLowerCase().contains(normalizedQuery);
      })
      .toList(growable: false);
}

List<Workout> _recentWorkouts(List<Workout> workouts, List<String> recentIds) {
  final workoutsById = <String, Workout>{};
  for (final workout in workouts) {
    workoutsById.putIfAbsent(workout.id, () => workout);
  }

  final seenIds = <String>{};
  final recentWorkouts = <Workout>[];
  for (final id in recentIds) {
    if (!seenIds.add(id)) continue;
    final workout = workoutsById[id];
    if (workout != null) recentWorkouts.add(workout);
  }
  return recentWorkouts;
}
