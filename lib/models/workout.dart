import 'exercise.dart';
import 'package:uuid/uuid.dart';

enum WorkoutType { amrap, forTime, tabata, emom }

enum WorkoutCategory {
  strength,
  cardio,
  hiit,
  mobility,
  endurance,
  flexibility,
  recovery,
  custom,
}

class Workout {
  final String id;
  final String name;
  final String description;
  final WorkoutType type;
  final List<Exercise> exercises;
  final int duration; // in seconds
  final int rounds;
  final int workTime; // in seconds, for Tabata
  final int restTime; // in seconds, for Tabata
  final int intervalTime; // in seconds, for EMOM
  final String iconName; // Icon name as string (e.g., 'fitness_center')
  final int colorValue; // Color value as integer
  final WorkoutCategory category; // Category of workout
  final int transitionTime; // Rest time between exercises in seconds
  final int
  restBetweenExercise; // Rest time specifically between exercises for AMRAP/FOR TIME
  final DateTime? updatedAt;

  Workout({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.exercises,
    required this.duration,
    this.rounds = 1,
    this.workTime = 20,
    this.restTime = 10,
    this.intervalTime = 60,
    this.iconName = 'fitness_center',
    this.colorValue = 0xFF2196F3, // Default blue color
    this.category = WorkoutCategory.custom,
    this.transitionTime = 0,
    this.restBetweenExercise = 0,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'type': type.toString(),
      'exercises': exercises.map((e) => e.toJson()).toList(),
      'duration': duration,
      'rounds': rounds,
      'workTime': workTime,
      'restTime': restTime,
      'intervalTime': intervalTime,
      'iconName': iconName,
      'colorValue': colorValue,
      'category': category.toString(),
      'transitionTime': transitionTime,
      'restBetweenExercise': restBetweenExercise,
      if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
    };
  }

  factory Workout.fromJson(Map<String, dynamic> json) {
    final type = _enumValue(
      WorkoutType.values,
      json['type'],
      WorkoutType.amrap,
    );
    final exercises = json['exercises'] is List
        ? (json['exercises'] as List)
              .whereType<Map>()
              .map((e) => Exercise.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : <Exercise>[];
    final workout = Workout(
      id: _stringValue(json['id']) ?? const Uuid().v4(),
      name: _stringValue(json['name']) ?? 'Untitled workout',
      description: _stringValue(json['description']) ?? '',
      type: type,
      exercises: exercises,
      duration: _intValue(json['duration']),
      rounds: _intValue(json['rounds'], fallback: 1),
      workTime: _intValue(json['workTime'], fallback: 20),
      restTime: _intValue(json['restTime'], fallback: 10),
      intervalTime: _intValue(json['intervalTime'], fallback: 60),
      iconName: _stringValue(json['iconName']) ?? 'fitness_center',
      colorValue: _intValue(json['colorValue'], fallback: 0xFF2196F3),
      category: _enumValue(
        WorkoutCategory.values,
        json['category'],
        WorkoutCategory.custom,
      ),
      transitionTime: _intValue(json['transitionTime']),
      restBetweenExercise: _intValue(json['restBetweenExercise']),
      updatedAt: _dateTimeValue(json['updatedAt']),
    );
    return workout;
  }

  Workout copyWith({
    String? id,
    String? name,
    String? description,
    WorkoutType? type,
    List<Exercise>? exercises,
    int? duration,
    int? rounds,
    int? workTime,
    int? restTime,
    int? intervalTime,
    String? iconName,
    int? colorValue,
    WorkoutCategory? category,
    int? transitionTime,
    int? restBetweenExercise,
    DateTime? updatedAt,
  }) {
    return Workout(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      type: type ?? this.type,
      exercises: exercises ?? this.exercises,
      duration: duration ?? this.duration,
      rounds: rounds ?? this.rounds,
      workTime: workTime ?? this.workTime,
      restTime: restTime ?? this.restTime,
      intervalTime: intervalTime ?? this.intervalTime,
      iconName: iconName ?? this.iconName,
      colorValue: colorValue ?? this.colorValue,
      category: category ?? this.category,
      transitionTime: transitionTime ?? this.transitionTime,
      restBetweenExercise: restBetweenExercise ?? this.restBetweenExercise,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

T _enumValue<T extends Enum>(List<T> values, Object? value, T fallback) {
  if (value is String) {
    return values.firstWhere(
      (item) => item.name == value || item.toString() == value,
      orElse: () => fallback,
    );
  }
  return fallback;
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
