import '../models/workout.dart';

/// Timer modes shared by saved workouts and standalone timers.
enum TimerMode { amrap, forTime, tabata, emom }

enum TimerSessionStatus { ready, running, paused, completed, finished }

enum TimerPhase { work, rest, transition }

enum TimerEventType {
  started,
  resumed,
  paused,
  phaseChanged,
  roundChanged,
  exerciseChanged,
  completed,
  finished,
  reset,
}

int _planInt(Object? value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

class TimerPlanValidationException implements Exception {
  final String message;

  const TimerPlanValidationException(this.message);

  @override
  String toString() => 'TimerPlanValidationException: $message';
}

/// Immutable configuration consumed by [TimerEngine].
class TimerPlan {
  final TimerMode mode;
  final Duration duration;
  final int rounds;
  final Duration workTime;
  final Duration restTime;
  final Duration intervalTime;
  final Duration transitionTime;
  final Duration restBetweenExercise;
  final List<Duration> exerciseDurations;

  const TimerPlan({
    required this.mode,
    this.duration = Duration.zero,
    this.rounds = 1,
    this.workTime = const Duration(seconds: 20),
    this.restTime = const Duration(seconds: 10),
    this.intervalTime = const Duration(minutes: 1),
    this.transitionTime = Duration.zero,
    this.restBetweenExercise = Duration.zero,
    this.exerciseDurations = const <Duration>[],
  });

  factory TimerPlan.fromWorkout(Workout workout) {
    return TimerPlan(
      mode: switch (workout.type) {
        WorkoutType.amrap => TimerMode.amrap,
        WorkoutType.forTime => TimerMode.forTime,
        WorkoutType.tabata => TimerMode.tabata,
        WorkoutType.emom => TimerMode.emom,
      },
      duration: Duration(seconds: workout.duration),
      rounds: workout.rounds,
      workTime: Duration(seconds: workout.workTime),
      restTime: Duration(seconds: workout.restTime),
      intervalTime: Duration(seconds: workout.intervalTime),
      transitionTime: Duration(seconds: workout.transitionTime),
      restBetweenExercise: Duration(seconds: workout.restBetweenExercise),
      exerciseDurations: workout.exercises
          .where((exercise) => exercise.isTimed && exercise.duration > 0)
          .map((exercise) => Duration(seconds: exercise.duration))
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'mode': mode.name,
      'durationMicros': duration.inMicroseconds,
      'rounds': rounds,
      'workTimeMicros': workTime.inMicroseconds,
      'restTimeMicros': restTime.inMicroseconds,
      'intervalTimeMicros': intervalTime.inMicroseconds,
      'transitionTimeMicros': transitionTime.inMicroseconds,
      'restBetweenExerciseMicros': restBetweenExercise.inMicroseconds,
      'exerciseDurationsMicros': exerciseDurations
          .map((duration) => duration.inMicroseconds)
          .toList(growable: false),
    };
  }

  factory TimerPlan.fromJson(Map<String, dynamic> json) {
    Duration duration(String key, {Duration fallback = Duration.zero}) {
      final value = json[key];
      if (value is int) return Duration(microseconds: value);
      if (value is num) return Duration(microseconds: value.toInt());
      return fallback;
    }

    final modeName = json['mode'];
    if (modeName is! String) {
      throw const FormatException('Timer plan is missing its mode.');
    }
    final mode = TimerMode.values.firstWhere(
      (value) => value.name == modeName,
      orElse: () => throw FormatException('Unsupported timer mode: $modeName'),
    );
    final rawExerciseDurations = json['exerciseDurationsMicros'];
    final exerciseDurations = rawExerciseDurations is List
        ? rawExerciseDurations
              .map((value) {
                if (value is int) return Duration(microseconds: value);
                if (value is num) return Duration(microseconds: value.toInt());
                throw const FormatException(
                  'Timer plan contains an invalid exercise duration.',
                );
              })
              .toList(growable: false)
        : const <Duration>[];

    final plan = TimerPlan(
      mode: mode,
      duration: duration('durationMicros'),
      rounds: _planInt(json['rounds'], 1),
      workTime: duration(
        'workTimeMicros',
        fallback: const Duration(seconds: 20),
      ),
      restTime: duration(
        'restTimeMicros',
        fallback: const Duration(seconds: 10),
      ),
      intervalTime: duration(
        'intervalTimeMicros',
        fallback: const Duration(minutes: 1),
      ),
      transitionTime: duration('transitionTimeMicros'),
      restBetweenExercise: duration('restBetweenExerciseMicros'),
      exerciseDurations: exerciseDurations,
    );
    plan.validate();
    return plan;
  }

  void validate() {
    if (rounds < 1) {
      throw const TimerPlanValidationException('Rounds must be at least 1.');
    }
    for (final value in <Duration>[
      duration,
      workTime,
      restTime,
      intervalTime,
      transitionTime,
      restBetweenExercise,
      ...exerciseDurations,
    ]) {
      if (value.isNegative) {
        throw const TimerPlanValidationException(
          'Timer durations cannot be negative.',
        );
      }
    }

    switch (mode) {
      case TimerMode.amrap:
        if (duration <= Duration.zero) {
          throw const TimerPlanValidationException(
            'AMRAP needs a positive time limit.',
          );
        }
      case TimerMode.forTime:
        // A zero duration is the supported "no time cap" configuration.
        if (duration < Duration.zero) {
          throw const TimerPlanValidationException(
            'FOR TIME duration cannot be negative.',
          );
        }
      case TimerMode.tabata:
        if (rounds < 1 ||
            workTime <= Duration.zero ||
            restTime <= Duration.zero) {
          throw const TimerPlanValidationException(
            'TABATA needs positive work/rest time and at least one round.',
          );
        }
      case TimerMode.emom:
        if (rounds < 1 || intervalTime <= Duration.zero) {
          throw const TimerPlanValidationException(
            'EMOM needs a positive interval and at least one round.',
          );
        }
    }

    if (exerciseDurations.any((value) => value <= Duration.zero)) {
      throw const TimerPlanValidationException(
        'Timed exercises need a positive duration.',
      );
    }
  }
}

class TimerState {
  final TimerSessionStatus status;
  final TimerPhase phase;
  final Duration elapsed;
  final Duration? remaining;
  final Duration? phaseDuration;
  final int currentRound;
  final int currentExerciseIndex;
  final int completedRounds;
  final DateTime? startedAt;
  final DateTime? lastUpdatedAt;

  const TimerState({
    required this.status,
    required this.phase,
    required this.elapsed,
    required this.remaining,
    required this.phaseDuration,
    required this.currentRound,
    required this.currentExerciseIndex,
    required this.completedRounds,
    required this.startedAt,
    required this.lastUpdatedAt,
  });

  factory TimerState.ready() {
    return const TimerState(
      status: TimerSessionStatus.ready,
      phase: TimerPhase.work,
      elapsed: Duration.zero,
      remaining: null,
      phaseDuration: null,
      currentRound: 1,
      currentExerciseIndex: 0,
      completedRounds: 0,
      startedAt: null,
      lastUpdatedAt: null,
    );
  }

  bool get isActive =>
      status == TimerSessionStatus.running ||
      status == TimerSessionStatus.paused;

  bool get isTerminal =>
      status == TimerSessionStatus.completed ||
      status == TimerSessionStatus.finished;

  TimerState copyWith({
    TimerSessionStatus? status,
    TimerPhase? phase,
    Duration? elapsed,
    Duration? remaining,
    bool clearRemaining = false,
    Duration? phaseDuration,
    bool clearPhaseDuration = false,
    int? currentRound,
    int? currentExerciseIndex,
    int? completedRounds,
    DateTime? startedAt,
    bool clearStartedAt = false,
    DateTime? lastUpdatedAt,
    bool clearLastUpdatedAt = false,
  }) {
    return TimerState(
      status: status ?? this.status,
      phase: phase ?? this.phase,
      elapsed: elapsed ?? this.elapsed,
      remaining: clearRemaining ? null : (remaining ?? this.remaining),
      phaseDuration: clearPhaseDuration
          ? null
          : (phaseDuration ?? this.phaseDuration),
      currentRound: currentRound ?? this.currentRound,
      currentExerciseIndex: currentExerciseIndex ?? this.currentExerciseIndex,
      completedRounds: completedRounds ?? this.completedRounds,
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      lastUpdatedAt: clearLastUpdatedAt
          ? null
          : (lastUpdatedAt ?? this.lastUpdatedAt),
    );
  }
}

class TimerEvent {
  final TimerEventType type;
  final DateTime at;
  final TimerPhase? phase;
  final int? round;
  final int? exerciseIndex;

  const TimerEvent({
    required this.type,
    required this.at,
    this.phase,
    this.round,
    this.exerciseIndex,
  });
}

class TimerTransition {
  final TimerState state;
  final List<TimerEvent> events;

  const TimerTransition(this.state, this.events);
}

/// Pure timestamp-driven timer state machine.
///
/// Widgets should call [advance] with the current wall-clock time instead of
/// decrementing a counter on every periodic tick. This keeps elapsed time
/// correct after backgrounding, dropped frames, and delayed callbacks.
class TimerEngine {
  final TimerPlan plan;

  TimerEngine(this.plan) {
    plan.validate();
  }

  TimerState initialState() => TimerState.ready();

  TimerTransition start(TimerState state, DateTime now) {
    if (state.status == TimerSessionStatus.running || state.isTerminal) {
      return TimerTransition(state, const <TimerEvent>[]);
    }
    if (state.status == TimerSessionStatus.paused) {
      return resume(state, now);
    }

    final configured = _configureInitialPhase(state);
    final started = configured.copyWith(
      status: TimerSessionStatus.running,
      startedAt: now,
      lastUpdatedAt: now,
    );
    return TimerTransition(started, [
      TimerEvent(type: TimerEventType.started, at: now, phase: started.phase),
    ]);
  }

  TimerTransition pause(TimerState state, DateTime now) {
    if (state.status != TimerSessionStatus.running) {
      return TimerTransition(state, const <TimerEvent>[]);
    }
    final advanced = advance(state, now);
    if (advanced.state.isTerminal) return advanced;
    final paused = advanced.state.copyWith(
      status: TimerSessionStatus.paused,
      lastUpdatedAt: now,
    );
    return TimerTransition(paused, [
      ...advanced.events,
      TimerEvent(type: TimerEventType.paused, at: now, phase: paused.phase),
    ]);
  }

  TimerTransition resume(TimerState state, DateTime now) {
    if (state.status != TimerSessionStatus.paused) {
      return TimerTransition(state, const <TimerEvent>[]);
    }
    final resumed = state.copyWith(
      status: TimerSessionStatus.running,
      lastUpdatedAt: now,
    );
    return TimerTransition(resumed, [
      TimerEvent(type: TimerEventType.resumed, at: now, phase: resumed.phase),
    ]);
  }

  TimerTransition reset(TimerState state, DateTime now) {
    final reset = _configureInitialPhase(TimerState.ready());
    return TimerTransition(reset, [
      TimerEvent(type: TimerEventType.reset, at: now, phase: reset.phase),
    ]);
  }

  TimerTransition finish(TimerState state, DateTime now) {
    if (!state.isActive || state.isTerminal) {
      return TimerTransition(state, const <TimerEvent>[]);
    }
    final advanced = state.status == TimerSessionStatus.running
        ? advance(state, now)
        : TimerTransition(state, const <TimerEvent>[]);
    if (advanced.state.isTerminal) return advanced;
    final finished = advanced.state.copyWith(
      status: TimerSessionStatus.finished,
      completedRounds: _completedRoundsOnFinish(advanced.state),
      lastUpdatedAt: now,
    );
    return TimerTransition(finished, [
      ...advanced.events,
      TimerEvent(type: TimerEventType.finished, at: now, phase: finished.phase),
    ]);
  }

  TimerTransition advance(TimerState state, DateTime now) {
    if (state.status != TimerSessionStatus.running ||
        state.lastUpdatedAt == null) {
      return TimerTransition(state, const <TimerEvent>[]);
    }
    if (now.isBefore(state.lastUpdatedAt!)) {
      return TimerTransition(state, const <TimerEvent>[]);
    }

    var current = state;
    var cursor = state.lastUpdatedAt!;
    var remainingDelta = now.difference(cursor);
    final events = <TimerEvent>[];

    while (remainingDelta > Duration.zero &&
        current.status == TimerSessionStatus.running) {
      final phaseRemaining = current.remaining;
      final configuredCap =
          (plan.mode == TimerMode.amrap || plan.mode == TimerMode.forTime) &&
              plan.duration > Duration.zero
          ? plan.duration
          : null;
      final capRemaining = configuredCap == null
          ? null
          : configuredCap - current.elapsed;
      if (capRemaining != null && capRemaining <= Duration.zero) {
        final completed = _complete(current, cursor);
        current = completed.state;
        events.addAll(completed.events);
        break;
      }
      if (phaseRemaining == null) {
        current = current.copyWith(
          elapsed: current.elapsed + remainingDelta,
          lastUpdatedAt: now,
        );
        remainingDelta = Duration.zero;
        break;
      }

      final step = capRemaining == null || capRemaining > phaseRemaining
          ? phaseRemaining
          : capRemaining;
      if (step > remainingDelta) {
        current = current.copyWith(
          elapsed: current.elapsed + remainingDelta,
          remaining: phaseRemaining - remainingDelta,
          lastUpdatedAt: now,
        );
        remainingDelta = Duration.zero;
        break;
      }

      final boundaryAt = cursor.add(step);
      current = current.copyWith(
        elapsed: current.elapsed + step,
        remaining: phaseRemaining - step,
        lastUpdatedAt: boundaryAt,
      );
      remainingDelta -= step;
      if (capRemaining != null && step == capRemaining) {
        final completed = _complete(current, boundaryAt);
        current = completed.state;
        events.addAll(completed.events);
        cursor = boundaryAt;
        break;
      }
      current = current.copyWith(remaining: Duration.zero);
      cursor = boundaryAt;

      final boundary = _onPhaseBoundary(current, boundaryAt);
      current = boundary.state;
      events.addAll(boundary.events);

      // A zero-length transition is legal. Process it once per state change,
      // but reject plans with zero-length primary phases during validation.
      if (phaseRemaining == Duration.zero && remainingDelta > Duration.zero) {
        cursor = cursor.add(const Duration(microseconds: 1));
        current = current.copyWith(lastUpdatedAt: cursor);
        remainingDelta -= const Duration(microseconds: 1);
      }
    }

    if (current.status == TimerSessionStatus.running &&
        current.lastUpdatedAt != now) {
      current = current.copyWith(lastUpdatedAt: now);
    }
    return TimerTransition(current, events);
  }

  TimerState _configureInitialPhase(TimerState state) {
    if (plan.mode == TimerMode.tabata) {
      return state.copyWith(
        phase: TimerPhase.work,
        remaining: plan.workTime,
        phaseDuration: plan.workTime,
        currentRound: 1,
      );
    }
    if (plan.mode == TimerMode.emom) {
      return state.copyWith(
        phase: TimerPhase.work,
        remaining: plan.intervalTime,
        phaseDuration: plan.intervalTime,
        currentRound: 1,
      );
    }

    final sequence = plan.exerciseDurations;
    if (sequence.isNotEmpty) {
      final first = sequence.first;
      return state.copyWith(
        phase: TimerPhase.work,
        remaining: first,
        phaseDuration: first,
        currentExerciseIndex: 0,
        currentRound: 1,
      );
    }

    final duration = plan.duration;
    return state.copyWith(
      phase: TimerPhase.work,
      remaining: duration > Duration.zero ? duration : null,
      phaseDuration: duration > Duration.zero ? duration : null,
    );
  }

  TimerTransition _onPhaseBoundary(TimerState state, DateTime at) {
    if (state.phase == TimerPhase.transition) {
      final nextDuration = plan.exerciseDurations[state.currentExerciseIndex];
      final eventType =
          state.currentExerciseIndex == 0 && state.currentRound > 1
          ? TimerEventType.roundChanged
          : TimerEventType.exerciseChanged;
      return TimerTransition(
        state.copyWith(
          phase: TimerPhase.work,
          remaining: nextDuration,
          phaseDuration: nextDuration,
        ),
        [
          TimerEvent(
            type: eventType,
            at: at,
            phase: TimerPhase.work,
            round: state.currentRound,
            exerciseIndex: state.currentExerciseIndex,
          ),
        ],
      );
    }

    switch (plan.mode) {
      case TimerMode.amrap:
        return _onSequenceBoundary(state, at, isAmrap: true);
      case TimerMode.forTime:
        if (plan.exerciseDurations.isNotEmpty) {
          return _onSequenceBoundary(state, at, isAmrap: false);
        }
        return _complete(state, at);
      case TimerMode.tabata:
        if (state.phase == TimerPhase.work) {
          if (state.currentRound >= plan.rounds) {
            return _complete(state, at);
          }
          return TimerTransition(
            state.copyWith(
              phase: TimerPhase.rest,
              remaining: plan.restTime,
              phaseDuration: plan.restTime,
              completedRounds: state.currentRound,
            ),
            [
              TimerEvent(
                type: TimerEventType.phaseChanged,
                at: at,
                phase: TimerPhase.rest,
                round: state.currentRound,
              ),
            ],
          );
        }
        final nextRound = state.currentRound + 1;
        return TimerTransition(
          state.copyWith(
            phase: TimerPhase.work,
            remaining: plan.workTime,
            phaseDuration: plan.workTime,
            currentRound: nextRound,
            completedRounds: nextRound - 1,
          ),
          [
            TimerEvent(
              type: TimerEventType.roundChanged,
              at: at,
              phase: TimerPhase.work,
              round: nextRound,
            ),
          ],
        );
      case TimerMode.emom:
        if (state.currentRound >= plan.rounds) {
          return _complete(state, at);
        }
        final nextRound = state.currentRound + 1;
        return TimerTransition(
          state.copyWith(
            remaining: plan.intervalTime,
            phaseDuration: plan.intervalTime,
            currentRound: nextRound,
            completedRounds: nextRound - 1,
          ),
          [
            TimerEvent(
              type: TimerEventType.roundChanged,
              at: at,
              phase: TimerPhase.work,
              round: nextRound,
            ),
          ],
        );
    }
  }

  TimerTransition _onSequenceBoundary(
    TimerState state,
    DateTime at, {
    required bool isAmrap,
  }) {
    final sequence = plan.exerciseDurations;
    if (sequence.isEmpty) return _complete(state, at);

    final isLastExercise = state.currentExerciseIndex >= sequence.length - 1;
    if (!isLastExercise) {
      final nextIndex = state.currentExerciseIndex + 1;
      final nextDuration = sequence[nextIndex];
      final gap = plan.restBetweenExercise > Duration.zero
          ? plan.restBetweenExercise
          : plan.transitionTime;
      if (gap > Duration.zero) {
        return TimerTransition(
          state.copyWith(
            phase: TimerPhase.transition,
            remaining: gap,
            phaseDuration: gap,
            currentExerciseIndex: nextIndex,
          ),
          [
            TimerEvent(
              type: TimerEventType.phaseChanged,
              at: at,
              phase: TimerPhase.transition,
              round: state.currentRound,
              exerciseIndex: nextIndex,
            ),
          ],
        );
      }
      return TimerTransition(
        state.copyWith(
          phase: TimerPhase.work,
          remaining: nextDuration,
          phaseDuration: nextDuration,
          currentExerciseIndex: nextIndex,
        ),
        [
          TimerEvent(
            type: TimerEventType.exerciseChanged,
            at: at,
            phase: TimerPhase.work,
            round: state.currentRound,
            exerciseIndex: nextIndex,
          ),
        ],
      );
    }

    final completedRound = state.currentRound;
    if (!isAmrap || plan.rounds > 1 && completedRound >= plan.rounds) {
      return _complete(state.copyWith(completedRounds: completedRound), at);
    }

    final gap = plan.restBetweenExercise > Duration.zero
        ? plan.restBetweenExercise
        : plan.transitionTime;
    final nextRound = completedRound + 1;
    if (gap > Duration.zero) {
      return TimerTransition(
        state.copyWith(
          phase: TimerPhase.transition,
          remaining: gap,
          phaseDuration: gap,
          currentRound: nextRound,
          currentExerciseIndex: 0,
          completedRounds: completedRound,
        ),
        [
          TimerEvent(
            type: TimerEventType.phaseChanged,
            at: at,
            phase: TimerPhase.transition,
            round: nextRound,
            exerciseIndex: 0,
          ),
        ],
      );
    }

    final first = sequence.first;
    return TimerTransition(
      state.copyWith(
        phase: TimerPhase.work,
        remaining: first,
        phaseDuration: first,
        currentRound: nextRound,
        currentExerciseIndex: 0,
        completedRounds: completedRound,
      ),
      [
        TimerEvent(
          type: TimerEventType.roundChanged,
          at: at,
          phase: TimerPhase.work,
          round: nextRound,
          exerciseIndex: 0,
        ),
      ],
    );
  }

  /// Rounds fully finished when the user stops mid-session. Derived from
  /// the phase/round position rather than trusting the tracked counter, so
  /// finishing during TABATA round 2 work reports 1 completed round instead
  /// of 0 (and states persisted by older builds stay correct).
  int _completedRoundsOnFinish(TimerState state) {
    final derived = switch (plan.mode) {
      TimerMode.tabata =>
        state.phase == TimerPhase.rest || state.phase == TimerPhase.transition
            ? state.currentRound
            : state.currentRound - 1,
      TimerMode.emom => state.currentRound - 1,
      TimerMode.amrap || TimerMode.forTime => state.completedRounds,
    };
    return derived < 0 ? 0 : derived;
  }

  TimerTransition _complete(TimerState state, DateTime at) {
    final completedRounds = switch (plan.mode) {
      // TABATA/EMOM only complete at the final work/interval boundary.
      TimerMode.tabata || TimerMode.emom => plan.rounds,
      // Sequence modes track fully finished rounds in the state; a plain
      // capped AMRAP/FOR TIME has no tracked rounds, so its single pass
      // counts as one.
      _ =>
        state.completedRounds > 0 ? state.completedRounds : state.currentRound,
    };
    final completed = state.copyWith(
      status: TimerSessionStatus.completed,
      remaining: Duration.zero,
      phaseDuration: state.phaseDuration,
      lastUpdatedAt: at,
      completedRounds: completedRounds,
    );
    return TimerTransition(completed, [
      TimerEvent(type: TimerEventType.completed, at: at, phase: state.phase),
    ]);
  }
}
