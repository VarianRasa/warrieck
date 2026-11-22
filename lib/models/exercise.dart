import 'package:uuid/uuid.dart';

class Exercise {
  final String id;
  final String name;
  final String description;
  final int reps;
  final int sets;
  final int duration; // in seconds, for timed exercises
  final bool isTimed;

  Exercise({
    required this.id,
    required this.name,
    required this.description,
    this.reps = 0,
    this.sets = 1,
    this.duration = 0,
    this.isTimed = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'reps': reps,
      'sets': sets,
      'duration': duration,
      'isTimed': isTimed,
    };
  }

  Exercise copyWith({
    String? id,
    String? name,
    String? description,
    int? reps,
    int? sets,
    int? duration,
    bool? isTimed,
  }) {
    return Exercise(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      reps: reps ?? this.reps,
      sets: sets ?? this.sets,
      duration: duration ?? this.duration,
      isTimed: isTimed ?? this.isTimed,
    );
  }

  factory Exercise.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawName = json['name'];
    final rawDescription = json['description'];
    return Exercise(
      id: rawId is String && rawId.trim().isNotEmpty
          ? rawId
          : const Uuid().v4(),
      name: rawName is String ? rawName : 'Untitled exercise',
      description: rawDescription is String ? rawDescription : '',
      reps: _intValue(json['reps']),
      sets: _intValue(json['sets'], fallback: 1),
      duration: _intValue(json['duration']),
      isTimed: json['isTimed'] == true,
    );
  }
}

int _intValue(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}
