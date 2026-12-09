import 'package:flutter_test/flutter_test.dart';
import 'package:warrieck/models/exercise.dart';
import 'package:warrieck/models/workout.dart';
import 'package:warrieck/models/workout_validation.dart';

Exercise exercise({bool timed = false, int duration = 0, int reps = 10}) =>
    Exercise(
      id: 'exercise-1',
      name: 'Burpee',
      description: '',
      isTimed: timed,
      duration: duration,
      reps: reps,
      sets: 1,
    );

Workout workout({
  WorkoutType type = WorkoutType.forTime,
  int duration = 0,
  int rounds = 3,
  int workTime = 20,
  int restTime = 10,
  int intervalTime = 60,
}) => Workout(
  id: 'workout-1',
  name: 'Test workout',
  description: '',
  type: type,
  exercises: [exercise()],
  duration: duration,
  rounds: rounds,
  workTime: workTime,
  restTime: restTime,
  intervalTime: intervalTime,
  transitionTime: 7,
  restBetweenExercise: 11,
);

void main() {
  test('accepts no-cap FOR TIME and preserves timing values', () {
    final value = workout();
    WorkoutValidator.validateWorkout(value);
    expect(value.rounds, 3);
    expect(value.transitionTime, 7);
    expect(value.restBetweenExercise, 11);
  });

  test('rejects invalid mode-specific timing', () {
    expect(
      () => WorkoutValidator.validateWorkout(workout(type: WorkoutType.amrap)),
      throwsA(isA<WorkoutValidationException>()),
    );
    expect(
      () => WorkoutValidator.validateWorkout(
        workout(type: WorkoutType.tabata, workTime: 0),
      ),
      throwsA(isA<WorkoutValidationException>()),
    );
    expect(
      () => WorkoutValidator.validateWorkout(
        workout(type: WorkoutType.emom, intervalTime: 0),
      ),
      throwsA(isA<WorkoutValidationException>()),
    );
  });

  test('timed exercises require a positive duration', () {
    expect(
      () => WorkoutValidator.validateExercise(exercise(timed: true)),
      throwsA(isA<WorkoutValidationException>()),
    );
    expect(
      () => WorkoutValidator.validateExercise(
        exercise(timed: true, duration: 30),
      ),
      returnsNormally,
    );
  });

  test('rep-based exercises require a positive rep count', () {
    expect(
      () => WorkoutValidator.validateExercise(exercise(reps: 0)),
      throwsA(isA<WorkoutValidationException>()),
    );
    // Timed exercises are prescribed by duration, so reps stay neutral.
    expect(
      () => WorkoutValidator.validateExercise(
        exercise(timed: true, duration: 30, reps: 0),
      ),
      returnsNormally,
    );
  });

  test('integer field validation rejects negative and malformed values', () {
    expect(
      WorkoutValidator.integerField('-1', label: 'Rounds', minimum: 1),
      isNotNull,
    );
    expect(
      WorkoutValidator.integerField('abc', label: 'Rounds', minimum: 1),
      isNotNull,
    );
    expect(
      WorkoutValidator.integerField('3', label: 'Rounds', minimum: 1),
      isNull,
    );
  });

  test('legacy exercise JSON receives safe identity and numeric defaults', () {
    final parsed = Exercise.fromJson({'name': 'Push-up'});
    expect(parsed.id, isNotEmpty);
    expect(parsed.name, 'Push-up');
    expect(parsed.sets, 1);
    expect(parsed.reps, 0);
  });
}
