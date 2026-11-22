import 'package:flutter_test/flutter_test.dart';
import 'package:warrieck/models/workout_history.dart';
import 'package:warrieck/services/workout_statistics_service.dart';

WorkoutHistory history({
  required String id,
  required String workoutId,
  required DateTime completedAt,
  WorkoutHistoryStatus status = WorkoutHistoryStatus.completed,
  int duration = 60,
  int totalRounds = 0,
  String? workoutName,
  String? workoutType,
  Map<String, dynamic> score = const <String, dynamic>{},
  Map<String, dynamic> snapshot = const <String, dynamic>{},
}) {
  return WorkoutHistory(
    id: id,
    workoutId: workoutId,
    workoutName: workoutName,
    workoutType: workoutType,
    workoutSnapshot: snapshot,
    completedAt: completedAt,
    duration: duration,
    totalRounds: totalRounds,
    status: status,
    score: score,
  );
}

void main() {
  final day1 = DateTime(2025, 1, 1, 8);
  final day2 = DateTime(2025, 1, 2, 8);
  final day3 = DateTime(2025, 1, 3, 8);

  test(
    'filters history by query and status without requiring a live workout',
    () {
      final entries = [
        history(
          id: 'a',
          workoutId: 'orphan-id',
          completedAt: day1,
          workoutName: 'Morning Engine',
          snapshot: {'name': 'Morning Engine'},
        ),
        history(
          id: 'b',
          workoutId: 'saved-id',
          completedAt: day2,
          status: WorkoutHistoryStatus.finishedEarly,
          workoutName: 'Evening Run',
        ),
      ];

      expect(
        WorkoutStatisticsService.filter(
          entries,
          query: 'morning',
        ).map((entry) => entry.id),
        ['a'],
      );
      expect(
        WorkoutStatisticsService.filter(
          entries,
          status: HistoryStatusFilter.finishedEarly,
        ).map((entry) => entry.id),
        ['b'],
      );
    },
  );

  test('calculates sessions, active time, and current/longest streaks', () {
    final entries = [
      history(id: 'a', workoutId: 'one', completedAt: day1, duration: 100),
      history(
        id: 'b',
        workoutId: 'two',
        completedAt: day2,
        duration: 200,
        status: WorkoutHistoryStatus.finishedEarly,
      ),
      history(
        id: 'c',
        workoutId: 'three',
        completedAt: day3,
        duration: 900,
        status: WorkoutHistoryStatus.abandoned,
      ),
    ];

    final stats = WorkoutStatisticsService.calculate(
      entries,
      now: DateTime(2025, 1, 3, 18),
    );

    expect(stats.sessionCount, 2);
    expect(stats.completedSessionCount, 1);
    expect(stats.activeTimeSeconds, 300);
    expect(stats.currentStreakDays, 2);
    expect(stats.longestStreakDays, 2);
  });

  test('selects lower FOR TIME and higher round personal bests', () {
    final entries = [
      history(
        id: 'slow',
        workoutId: 'for-time-id',
        completedAt: day1,
        workoutName: 'Race',
        workoutType: 'forTime',
        duration: 180,
        score: {'elapsedSeconds': 180},
      ),
      history(
        id: 'fast',
        workoutId: 'for-time-id',
        completedAt: day2,
        workoutName: 'Race',
        workoutType: 'forTime',
        duration: 120,
        score: {'elapsedSeconds': 120},
      ),
      history(
        id: 'low-rounds',
        workoutId: 'amrap-id',
        completedAt: day1,
        workoutType: 'amrap',
        totalRounds: 4,
      ),
      history(
        id: 'high-rounds',
        workoutId: 'amrap-id',
        completedAt: day2,
        workoutType: 'amrap',
        totalRounds: 7,
      ),
    ];

    final stats = WorkoutStatisticsService.calculate(entries, now: day3);

    expect(stats.personalBests['for-time-id']!.id, 'fast');
    expect(stats.personalBests['amrap-id']!.id, 'high-rounds');
  });
}
