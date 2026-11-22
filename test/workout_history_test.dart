import 'package:flutter_test/flutter_test.dart';
import 'package:warrieck/models/workout_history.dart';

void main() {
  test('reads legacy history with safe defaults', () {
    final history = WorkoutHistory.fromJson({
      'id': 'legacy',
      'workoutId': 'workout',
      'completedAt': '2025-01-01T12:00:00.000Z',
      'duration': 90,
      'totalRounds': 3,
      'performance': {'reps': 20},
    });

    expect(history.id, 'legacy');
    expect(history.status, WorkoutHistoryStatus.completed);
    expect(history.workoutName, isNull);
    expect(history.score, isEmpty);
    expect(history.notes, isEmpty);
    expect(history.performance['reps'], 20);
  });

  test('round-trips the expanded result contract', () {
    final original = WorkoutHistory(
      id: 'history',
      workoutId: 'workout',
      workoutName: 'Morning WOD',
      workoutType: 'amrap',
      workoutSnapshot: {'duration': 600, 'rounds': 1},
      completedAt: DateTime.utc(2025, 1, 1, 12),
      startedAt: DateTime.utc(2025, 1, 1, 11, 50),
      duration: 600,
      totalRounds: 8,
      status: WorkoutHistoryStatus.finishedEarly,
      score: {'rounds': 8, 'reps': 4},
      completedExercises: ['push-ups'],
      performance: {'pace': 1.2},
      notes: 'Strong finish',
      updatedAt: DateTime.utc(2025, 1, 2, 12),
    );

    final restored = WorkoutHistory.fromJson(original.toJson());
    expect(restored.toJson(), original.toJson());
    expect(restored.status, WorkoutHistoryStatus.finishedEarly);
    expect(restored.workoutSnapshot['duration'], 600);
  });

  test('rejects records without required identity or timestamp', () {
    expect(
      () => WorkoutHistory.fromJson({'workoutId': 'missing-id'}),
      throwsA(isA<FormatException>()),
    );
  });
}
