import '../models/workout_history.dart';

/// Status choices used by the history list without coupling the UI to model
/// enum labels.
enum HistoryStatusFilter { all, completed, finishedEarly, abandoned }

class WorkoutStatistics {
  final int sessionCount;
  final int completedSessionCount;
  final int activeTimeSeconds;
  final int currentStreakDays;
  final int longestStreakDays;
  final Map<String, WorkoutHistory> personalBests;

  const WorkoutStatistics({
    required this.sessionCount,
    required this.completedSessionCount,
    required this.activeTimeSeconds,
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.personalBests,
  });
}

/// Deterministic, null-safe analytics over immutable history snapshots.
class WorkoutStatisticsService {
  const WorkoutStatisticsService._();

  static List<WorkoutHistory> filter(
    Iterable<WorkoutHistory> entries, {
    String query = '',
    HistoryStatusFilter status = HistoryStatusFilter.all,
    DateTime? from,
    DateTime? to,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    return entries
        .where((entry) {
          if (status != HistoryStatusFilter.all &&
              entry.status != _statusFor(status)) {
            return false;
          }
          if (from != null && entry.completedAt.isBefore(from)) return false;
          if (to != null && entry.completedAt.isAfter(to)) return false;
          if (normalizedQuery.isEmpty) return true;

          final searchable = [
            entry.workoutId,
            entry.workoutName ?? '',
            entry.workoutType ?? '',
            entry.workoutSnapshot['name']?.toString() ?? '',
            entry.workoutSnapshot['type']?.toString() ?? '',
            entry.notes,
            ...entry.completedExercises,
          ].join(' ').toLowerCase();
          return searchable.contains(normalizedQuery);
        })
        .toList(growable: false);
  }

  static WorkoutStatistics calculate(
    Iterable<WorkoutHistory> entries, {
    DateTime? now,
  }) {
    final successful = entries
        .where((entry) => entry.status != WorkoutHistoryStatus.abandoned)
        .toList(growable: false);
    final dates =
        successful.map((entry) => _day(entry.completedAt)).toSet().toList()
          ..sort();

    final streaks = _streaks(dates, _day(now ?? DateTime.now()));
    return WorkoutStatistics(
      sessionCount: successful.length,
      completedSessionCount: successful
          .where((entry) => entry.status == WorkoutHistoryStatus.completed)
          .length,
      activeTimeSeconds: successful.fold<int>(
        0,
        (total, entry) => total + (entry.duration < 0 ? 0 : entry.duration),
      ),
      currentStreakDays: streaks.$1,
      longestStreakDays: streaks.$2,
      personalBests: _personalBests(successful),
    );
  }

  static Map<String, WorkoutHistory> _personalBests(
    Iterable<WorkoutHistory> entries,
  ) {
    final best = <String, WorkoutHistory>{};
    for (final entry in entries) {
      final key = entry.workoutId;
      final previous = best[key];
      if (previous == null || _isBetter(entry, previous)) {
        best[key] = entry;
      }
    }
    return best;
  }

  static bool _isBetter(WorkoutHistory candidate, WorkoutHistory previous) {
    final type =
        (candidate.workoutType ??
                candidate.workoutSnapshot['type']?.toString() ??
                '')
            .toLowerCase();
    if (type.contains('fortime') || type.contains('for_time')) {
      final candidateSeconds = _scoreSeconds(candidate);
      final previousSeconds = _scoreSeconds(previous);
      if (candidateSeconds != null && previousSeconds != null) {
        return candidateSeconds < previousSeconds;
      }
      return candidate.duration < previous.duration;
    }
    if (candidate.totalRounds != previous.totalRounds) {
      return candidate.totalRounds > previous.totalRounds;
    }
    return candidate.completedAt.isAfter(previous.completedAt);
  }

  static int? _scoreSeconds(WorkoutHistory entry) {
    final value = entry.score['elapsedSeconds'] ?? entry.score['duration'];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return value is String ? int.tryParse(value) : null;
  }

  static (int current, int longest) _streaks(
    List<DateTime> dates,
    DateTime today,
  ) {
    if (dates.isEmpty) return (0, 0);

    var longest = 1;
    var run = 1;
    for (var index = 1; index < dates.length; index++) {
      if (dates[index].difference(dates[index - 1]).inDays == 1) {
        run++;
        if (run > longest) longest = run;
      } else {
        run = 1;
      }
    }

    final mostRecent = dates.last;
    if (today.difference(mostRecent).inDays > 1) return (0, longest);
    var current = 1;
    for (var index = dates.length - 1; index > 0; index--) {
      if (dates[index].difference(dates[index - 1]).inDays != 1) break;
      current++;
    }
    return (current, longest);
  }

  /// Calendar-day bucket in the device's local timezone. History timestamps
  /// are stored in UTC, so using their raw fields would shift late-evening
  /// local sessions into the next UTC day and corrupt streaks. The result is
  /// anchored in UTC so day differences stay exact across DST transitions.
  static DateTime _day(DateTime value) {
    final local = value.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  static WorkoutHistoryStatus _statusFor(HistoryStatusFilter status) {
    switch (status) {
      case HistoryStatusFilter.completed:
        return WorkoutHistoryStatus.completed;
      case HistoryStatusFilter.finishedEarly:
        return WorkoutHistoryStatus.finishedEarly;
      case HistoryStatusFilter.abandoned:
        return WorkoutHistoryStatus.abandoned;
      case HistoryStatusFilter.all:
        return WorkoutHistoryStatus.completed;
    }
  }
}
