import 'package:shared_preferences/shared_preferences.dart';

const _favoriteWorkoutsKey = 'favorite_workout_ids';
const _recentWorkoutsKey = 'recent_workout_ids';

/// Local-only retention metadata. Workout definitions remain in the workout
/// collection, so deleting a workout also removes its favorite marker.
class WorkoutPreferencesService {
  const WorkoutPreferencesService._();

  static Future<Set<String>> readFavorites(SharedPreferences prefs) async {
    return (prefs.getStringList(_favoriteWorkoutsKey) ?? const <String>[])
        .toSet();
  }

  static Future<Set<String>> toggleFavorite(
    SharedPreferences prefs,
    String workoutId,
  ) async {
    final favorites = await readFavorites(prefs);
    if (!favorites.add(workoutId)) favorites.remove(workoutId);
    await _writeIds(prefs, _favoriteWorkoutsKey, favorites);
    return favorites;
  }

  static Future<void> removeWorkout(
    SharedPreferences prefs,
    String workoutId,
  ) async {
    final favorites = await readFavorites(prefs)
      ..remove(workoutId);
    final recents = await readRecent(prefs);
    recents.remove(workoutId);
    await _writeIds(prefs, _favoriteWorkoutsKey, favorites);
    await _writeIds(prefs, _recentWorkoutsKey, recents);
  }

  static Future<List<String>> readRecent(SharedPreferences prefs) async {
    return (prefs.getStringList(_recentWorkoutsKey) ?? const <String>[]).toList(
      growable: true,
    );
  }

  static Future<List<String>> recordRecent(
    SharedPreferences prefs,
    String workoutId, {
    int limit = 10,
  }) async {
    final recent = await readRecent(prefs)
      ..remove(workoutId)
      ..insert(0, workoutId);
    if (recent.length > limit) recent.removeRange(limit, recent.length);
    await _writeIds(
      prefs,
      _recentWorkoutsKey,
      recent.toSet(),
      preserveOrder: true,
    );
    return recent;
  }

  static Future<void> _writeIds(
    SharedPreferences prefs,
    String key,
    Iterable<String> ids, {
    bool preserveOrder = false,
  }) async {
    final values = ids.toList(growable: false);
    if (!preserveOrder) values.sort();
    await prefs.setStringList(key, values);
  }

  /// Useful for backup adapters without exposing storage key constants.
  static Map<String, dynamic> encodeForBackup(SharedPreferences prefs) {
    return {
      _favoriteWorkoutsKey: prefs.getStringList(_favoriteWorkoutsKey) ?? [],
      _recentWorkoutsKey: prefs.getStringList(_recentWorkoutsKey) ?? [],
    };
  }

  static Future<void> restoreFromBackup(
    SharedPreferences prefs,
    Map<String, dynamic> data,
  ) async {
    final favorites = _stringList(data[_favoriteWorkoutsKey]);
    final recent = _stringList(data[_recentWorkoutsKey]);
    await prefs.setStringList(_favoriteWorkoutsKey, favorites);
    await prefs.setStringList(_recentWorkoutsKey, recent);
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) return const <String>[];
    return value.whereType<String>().where((id) => id.isNotEmpty).toList();
  }
}
