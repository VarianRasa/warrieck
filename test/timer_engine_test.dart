import 'package:flutter_test/flutter_test.dart';
import 'package:warrieck/models/workout.dart';
import 'package:warrieck/timer/timer_engine.dart';

void main() {
  group('TimerPlan', () {
    test('rejects invalid mode configuration', () {
      expect(
        () => TimerEngine(const TimerPlan(mode: TimerMode.amrap)),
        throwsA(isA<TimerPlanValidationException>()),
      );
      expect(
        () => TimerEngine(
          const TimerPlan(
            mode: TimerMode.emom,
            rounds: 2,
            intervalTime: Duration.zero,
          ),
        ),
        throwsA(isA<TimerPlanValidationException>()),
      );
    });

    test('serializes and restores a timer plan', () {
      const plan = TimerPlan(
        mode: TimerMode.forTime,
        duration: Duration(seconds: 90),
        rounds: 3,
        workTime: Duration(seconds: 20),
        restTime: Duration(seconds: 10),
        intervalTime: Duration(seconds: 45),
        transitionTime: Duration(seconds: 2),
        restBetweenExercise: Duration(seconds: 4),
        exerciseDurations: [Duration(seconds: 8)],
      );

      final restored = TimerPlan.fromJson(plan.toJson());

      expect(restored.mode, plan.mode);
      expect(restored.duration, plan.duration);
      expect(restored.rounds, plan.rounds);
      expect(restored.workTime, plan.workTime);
      expect(restored.restTime, plan.restTime);
      expect(restored.intervalTime, plan.intervalTime);
      expect(restored.transitionTime, plan.transitionTime);
      expect(restored.restBetweenExercise, plan.restBetweenExercise);
      expect(restored.exerciseDurations, plan.exerciseDurations);
    });

    test('maps workout configuration without losing timing fields', () {
      final plan = TimerPlan.fromWorkout(
        Workout(
          id: 'id',
          name: 'Test',
          description: '',
          type: WorkoutType.tabata,
          exercises: const [],
          duration: 90,
          rounds: 4,
          workTime: 30,
          restTime: 15,
          intervalTime: 45,
          transitionTime: 3,
          restBetweenExercise: 5,
        ),
      );

      expect(plan.mode, TimerMode.tabata);
      expect(plan.rounds, 4);
      expect(plan.workTime, const Duration(seconds: 30));
      expect(plan.restTime, const Duration(seconds: 15));
      expect(plan.intervalTime, const Duration(seconds: 45));
      expect(plan.transitionTime, const Duration(seconds: 3));
      expect(plan.restBetweenExercise, const Duration(seconds: 5));
    });
  });

  group('TimerEngine', () {
    final startTime = DateTime(2025, 1, 1, 12);

    test('pause and resume use elapsed timestamps instead of tick count', () {
      final engine = TimerEngine(
        const TimerPlan(mode: TimerMode.amrap, duration: Duration(seconds: 10)),
      );
      var state = engine.initialState();

      state = engine.start(state, startTime).state;
      state = engine
          .advance(state, startTime.add(const Duration(seconds: 3)))
          .state;
      expect(state.elapsed, const Duration(seconds: 3));
      expect(state.remaining, const Duration(seconds: 7));

      state = engine
          .pause(state, startTime.add(const Duration(seconds: 5)))
          .state;
      expect(state.status, TimerSessionStatus.paused);
      expect(state.elapsed, const Duration(seconds: 5));
      expect(state.remaining, const Duration(seconds: 5));

      state = engine
          .resume(state, startTime.add(const Duration(seconds: 20)))
          .state;
      state = engine
          .advance(state, startTime.add(const Duration(seconds: 23)))
          .state;
      expect(state.elapsed, const Duration(seconds: 8));
      expect(state.remaining, const Duration(seconds: 2));
    });

    test('completes capped AMRAP after a background gap', () {
      final engine = TimerEngine(
        const TimerPlan(mode: TimerMode.amrap, duration: Duration(seconds: 5)),
      );
      var state = engine.start(engine.initialState(), startTime).state;

      final transition = engine.advance(
        state,
        startTime.add(const Duration(seconds: 30)),
      );
      state = transition.state;

      expect(state.status, TimerSessionStatus.completed);
      expect(state.elapsed, const Duration(seconds: 5));
      expect(transition.events.map((event) => event.type), [
        TimerEventType.completed,
      ]);
    });

    test('FOR TIME without a cap completes only on manual finish', () {
      final engine = TimerEngine(const TimerPlan(mode: TimerMode.forTime));
      var state = engine.start(engine.initialState(), startTime).state;
      state = engine
          .advance(state, startTime.add(const Duration(seconds: 12)))
          .state;

      expect(state.status, TimerSessionStatus.running);
      expect(state.elapsed, const Duration(seconds: 12));

      final finished = engine.finish(
        state,
        startTime.add(const Duration(seconds: 15)),
      );
      expect(finished.state.status, TimerSessionStatus.finished);
      expect(finished.state.elapsed, const Duration(seconds: 15));
      expect(finished.events.single.type, TimerEventType.finished);
    });

    test('TABATA completes exactly after final work interval', () {
      final engine = TimerEngine(
        const TimerPlan(
          mode: TimerMode.tabata,
          rounds: 2,
          workTime: Duration(seconds: 2),
          restTime: Duration(seconds: 1),
        ),
      );
      var state = engine.start(engine.initialState(), startTime).state;
      state = engine
          .advance(state, startTime.add(const Duration(seconds: 2)))
          .state;
      expect(state.phase, TimerPhase.rest);
      expect(state.currentRound, 1);

      state = engine
          .advance(state, startTime.add(const Duration(seconds: 3)))
          .state;
      expect(state.phase, TimerPhase.work);
      expect(state.currentRound, 2);

      final finalTransition = engine.advance(
        state,
        startTime.add(const Duration(seconds: 5)),
      );
      expect(finalTransition.state.status, TimerSessionStatus.completed);
      expect(finalTransition.state.elapsed, const Duration(seconds: 5));
    });

    test('EMOM honors intervalTime and round count', () {
      final engine = TimerEngine(
        const TimerPlan(
          mode: TimerMode.emom,
          rounds: 3,
          intervalTime: Duration(seconds: 4),
        ),
      );
      var state = engine.start(engine.initialState(), startTime).state;
      state = engine
          .advance(state, startTime.add(const Duration(seconds: 4)))
          .state;
      expect(state.status, TimerSessionStatus.running);
      expect(state.currentRound, 2);
      expect(state.remaining, const Duration(seconds: 4));

      state = engine
          .advance(state, startTime.add(const Duration(seconds: 8)))
          .state;
      expect(state.currentRound, 3);

      state = engine
          .advance(state, startTime.add(const Duration(seconds: 12)))
          .state;
      expect(state.status, TimerSessionStatus.completed);
      expect(state.elapsed, const Duration(seconds: 12));
    });

    test('FOR TIME transitions through timed exercises and completes', () {
      final engine = TimerEngine(
        const TimerPlan(
          mode: TimerMode.forTime,
          exerciseDurations: [Duration(seconds: 2), Duration(seconds: 3)],
          transitionTime: Duration(seconds: 1),
        ),
      );
      var state = engine.start(engine.initialState(), startTime).state;

      state = engine
          .advance(state, startTime.add(const Duration(seconds: 2)))
          .state;
      expect(state.phase, TimerPhase.transition);
      expect(state.remaining, const Duration(seconds: 1));

      state = engine
          .advance(state, startTime.add(const Duration(seconds: 3)))
          .state;
      expect(state.currentExerciseIndex, 1);
      expect(state.remaining, const Duration(seconds: 3));

      state = engine
          .advance(state, startTime.add(const Duration(seconds: 6)))
          .state;
      expect(state.status, TimerSessionStatus.completed);
      expect(state.elapsed, const Duration(seconds: 6));
    });
  });
}
