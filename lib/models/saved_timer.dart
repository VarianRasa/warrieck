class SavedTimer {
  final String id;
  final String name;
  final String type; // 'amrap', 'forTime', 'tabata', 'emom'
  final Map<String, dynamic> settings;
  final DateTime savedAt;
  final DateTime? updatedAt;

  SavedTimer({
    required this.id,
    required this.name,
    required this.type,
    required this.settings,
    required this.savedAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'settings': settings,
      'savedAt': savedAt.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
    };
  }

  SavedTimer copyWith({
    String? id,
    String? name,
    String? type,
    Map<String, dynamic>? settings,
    DateTime? savedAt,
    DateTime? updatedAt,
  }) {
    return SavedTimer(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      settings: settings ?? this.settings,
      savedAt: savedAt ?? this.savedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory SavedTimer.fromJson(Map<String, dynamic> json) {
    final id = _stringValue(json['id']);
    final name = _stringValue(json['name']);
    final type = _stringValue(json['type']);
    final rawSettings = json['settings'];
    final savedAt = _dateValue(json['savedAt']);
    final updatedAt = _dateValue(json['updatedAt']);
    if (id == null || name == null || type == null || savedAt == null) {
      throw const FormatException('Saved timer is missing required fields.');
    }
    if (rawSettings is! Map) {
      throw const FormatException('Saved timer settings are invalid.');
    }
    return SavedTimer(
      id: id,
      name: name,
      type: type,
      settings: Map<String, dynamic>.from(rawSettings),
      savedAt: savedAt,
      updatedAt: updatedAt,
    );
  }
}

String? _stringValue(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value.trim();
  return null;
}

DateTime? _dateValue(Object? value) {
  if (value is DateTime) return value.toUtc();
  if (value is String) return DateTime.tryParse(value)?.toUtc();
  return null;
}
