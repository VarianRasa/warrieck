import 'package:uuid/uuid.dart';

/// Result state for a workout session.
enum WorkoutHistoryStatus { completed, finishedEarly, abandoned }

class WorkoutHistory {
  static const int currentSchemaVersion = 2;

  final String id;
  final String workoutId;
  final String? workoutName;
  final String? workoutType;
  final Map<String, dynamic> workoutSnapshot;
  final DateTime completedAt;
  final DateTime? startedAt;
  final int duration; // Actual active/session duration in seconds.
  final int totalRounds;
  final WorkoutHistoryStatus status;
  final Map<String, dynamic> score;
  final List<String> completedExercises;
  final Map<String, dynamic> performance;
  final String notes;
  final DateTime? updatedAt;

  WorkoutHistory({
    String? id,
    required this.workoutId,
    this.workoutName,
    this.workoutType,
    this.workoutSnapshot = const <String, dynamic>{},
    required this.completedAt,
    this.startedAt,
    required this.duration,
    required this.totalRounds,
    this.status = WorkoutHistoryStatus.completed,
    this.score = const <String, dynamic>{},
    this.completedExercises = const <String>[],
    this.performance = const <String, dynamic>{},
    this.notes = '',
    this.updatedAt,
  }) : id = id ?? const Uuid().v4();

  bool get isSuccessful => status == WorkoutHistoryStatus.completed;

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': currentSchemaVersion,
      'id': id,
      'workoutId': workoutId,
      if (workoutName != null) 'workoutName': workoutName,
      if (workoutType != null) 'workoutType': workoutType,
      'workoutSnapshot': workoutSnapshot,
      'completedAt': completedAt.toIso8601String(),
      if (startedAt != null) 'startedAt': startedAt!.toIso8601String(),
      'duration': duration,
      'totalRounds': totalRounds,
      'status': status.name,
      'score': score,
      'completedExercises': completedExercises,
      'performance': performance,
      'notes': notes,
      if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
    };
  }

  factory WorkoutHistory.fromJson(Map<String, dynamic> json) {
    final id = _stringValue(json['id']);
    final workoutId = _stringValue(json['workoutId']);
    final completedAt = _dateTimeValue(json['completedAt']);
    if (id == null || workoutId == null || completedAt == null) {
      throw const FormatException(
        'Workout history is missing required fields.',
      );
    }

    return WorkoutHistory(
      id: id,
      workoutId: workoutId,
      workoutName: _stringValue(json['workoutName']),
      workoutType: _stringValue(json['workoutType'] ?? json['type']),
      workoutSnapshot: _mapValue(json['workoutSnapshot']),
      completedAt: completedAt,
      startedAt: _dateTimeValue(json['startedAt']),
      duration: _intValue(json['duration']),
      totalRounds: _intValue(json['totalRounds'], fallback: 0),
      status: _statusValue(json['status']),
      score: _mapValue(json['score']),
      completedExercises: _stringListValue(json['completedExercises']),
      performance: _mapValue(json['performance']),
      notes: _stringValue(json['notes']) ?? '',
      updatedAt: _dateTimeValue(json['updatedAt']),
    );
  }

  WorkoutHistory copyWith({
    String? workoutName,
    String? workoutType,
    Map<String, dynamic>? workoutSnapshot,
    DateTime? completedAt,
    DateTime? startedAt,
    int? duration,
    int? totalRounds,
    WorkoutHistoryStatus? status,
    Map<String, dynamic>? score,
    List<String>? completedExercises,
    Map<String, dynamic>? performance,
    String? notes,
    DateTime? updatedAt,
  }) {
    return WorkoutHistory(
      id: id,
      workoutId: workoutId,
      workoutName: workoutName ?? this.workoutName,
      workoutType: workoutType ?? this.workoutType,
      workoutSnapshot: workoutSnapshot ?? this.workoutSnapshot,
      completedAt: completedAt ?? this.completedAt,
      startedAt: startedAt ?? this.startedAt,
      duration: duration ?? this.duration,
      totalRounds: totalRounds ?? this.totalRounds,
      status: status ?? this.status,
      score: score ?? this.score,
      completedExercises: completedExercises ?? this.completedExercises,
      performance: performance ?? this.performance,
      notes: notes ?? this.notes,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

String? _stringValue(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value;
  return null;
}

int _intValue(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

DateTime? _dateTimeValue(Object? value) {
  if (value is DateTime) return value.toUtc();
  if (value is String) return DateTime.tryParse(value)?.toUtc();
  return null;
}

Map<String, dynamic> _mapValue(Object? value) {
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  return <String, dynamic>{};
}

List<String> _stringListValue(Object? value) {
  if (value is! List) return const <String>[];
  return value.whereType<String>().toList(growable: false);
}

WorkoutHistoryStatus _statusValue(Object? value) {
  if (value is String) {
    return WorkoutHistoryStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => WorkoutHistoryStatus.completed,
    );
  }
  return WorkoutHistoryStatus.completed;
}
