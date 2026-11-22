import 'package:flutter_test/flutter_test.dart';
import 'package:warrieck/models/workout.dart';
import 'package:warrieck/services/workout_filter.dart';

void main() {
  final strengthWorkout = Workout(
    id: 'strength',
    name: 'Morning Lift',
    description: 'Heavy barbell practice',
    type: WorkoutType.emom,
    exercises: [],
    duration: 600,
    category: WorkoutCategory.strength,
  );
  final cardioWorkout = Workout(
    id: 'cardio',
    name: 'Quick Circuit',
    description: 'Fast bodyweight rounds',
    type: WorkoutType.forTime,
    exercises: [],
    duration: 300,
    category: WorkoutCategory.cardio,
  );

  test('searches workout name, description, category, and timer type', () {
    final workouts = [strengthWorkout, cardioWorkout];

    expect(
      filterWorkouts(
        workouts: workouts,
        query: '  BARBELL ',
        filter: WorkoutListFilter.all,
        favoriteIds: const {},
        recentIds: const [],
      ),
      [strengthWorkout],
    );
    expect(
      filterWorkouts(
        workouts: workouts,
        query: 'cardio',
        filter: WorkoutListFilter.all,
        favoriteIds: const {},
        recentIds: const [],
      ),
      [cardioWorkout],
    );
    expect(
      filterWorkouts(
        workouts: workouts,
        query: 'emom',
        filter: WorkoutListFilter.all,
        favoriteIds: const {},
        recentIds: const [],
      ),
      [strengthWorkout],
    );
  });

  test('filters favorites and keeps valid recent IDs newest-first once', () {
    final workouts = [strengthWorkout, cardioWorkout];

    expect(
      filterWorkouts(
        workouts: workouts,
        query: '',
        filter: WorkoutListFilter.favorites,
        favoriteIds: const {'cardio'},
        recentIds: const [],
      ),
      [cardioWorkout],
    );
    expect(
      filterWorkouts(
        workouts: workouts,
        query: '',
        filter: WorkoutListFilter.recent,
        favoriteIds: const {},
        recentIds: const ['cardio', 'missing', 'cardio', 'strength'],
      ),
      [cardioWorkout, strengthWorkout],
    );
  });
}
