import 'exercise.dart';
import 'workout.dart';

/// Raised when a workout or exercise would produce an invalid timer plan.
class WorkoutValidationException implements Exception {
  final String message;

  const WorkoutValidationException(this.message);

  @override
  String toString() => 'WorkoutValidationException: $message';
}

/// Pure validation shared by forms and persistence boundaries.
class WorkoutValidator {
  const WorkoutValidator._();

  static void validateExercise(Exercise exercise) {
    if (exercise.id.trim().isEmpty) {
      throw const WorkoutValidationException('Exercise ID is required.');
    }
    if (exercise.name.trim().isEmpty) {
      throw const WorkoutValidationException('Exercise name is required.');
    }
    if (exercise.reps < 0) {
      throw const WorkoutValidationException('Reps cannot be negative.');
    }
    if (!exercise.isTimed && exercise.reps < 1) {
      throw const WorkoutValidationException(
        'Rep-based exercises need at least 1 rep.',
      );
    }
    if (exercise.sets < 1) {
      throw const WorkoutValidationException('Sets must be at least 1.');
    }
    if (exercise.isTimed && exercise.duration <= 0) {
      throw const WorkoutValidationException(
        'Timed exercises need a positive duration.',
      );
    }
    if (!exercise.isTimed && exercise.duration < 0) {
      throw const WorkoutValidationException('Exercise duration is invalid.');
    }
  }

  static void validateWorkout(Workout workout) {
    if (workout.id.trim().isEmpty) {
      throw const WorkoutValidationException('Workout ID is required.');
    }
    if (workout.name.trim().isEmpty) {
      throw const WorkoutValidationException('Workout name is required.');
    }
    if (workout.exercises.isEmpty) {
      throw const WorkoutValidationException(
        'A workout needs at least one exercise.',
      );
    }
    if (workout.rounds < 1) {
      throw const WorkoutValidationException('Rounds must be at least 1.');
    }
    if (workout.duration < 0 ||
        workout.transitionTime < 0 ||
        workout.restBetweenExercise < 0 ||
        workout.workTime < 0 ||
        workout.restTime < 0 ||
        workout.intervalTime < 0) {
      throw const WorkoutValidationException(
        'Workout timing values cannot be negative.',
      );
    }

    if (workout.type == WorkoutType.amrap && workout.duration <= 0) {
      throw const WorkoutValidationException(
        'AMRAP needs a positive time limit.',
      );
    }
    if (workout.type == WorkoutType.tabata &&
        (workout.workTime <= 0 || workout.restTime <= 0)) {
      throw const WorkoutValidationException(
        'TABATA needs positive work and rest time.',
      );
    }
    if (workout.type == WorkoutType.emom && workout.intervalTime <= 0) {
      throw const WorkoutValidationException('EMOM needs a positive interval.');
    }

    for (final exercise in workout.exercises) {
      validateExercise(exercise);
    }
  }

  static String? integerField(
    String? value, {
    required String label,
    int minimum = 0,
    int? maximum,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Please enter $label';
    final parsed = int.tryParse(text);
    if (parsed == null) return 'Please enter a valid number';
    if (parsed < minimum) {
      return '$label must be at least $minimum';
    }
    if (maximum != null && parsed > maximum) {
      return '$label must be at most $maximum';
    }
    return null;
  }
}
