import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warrieck/services/workout_preferences_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('toggles favorites and removes retention data with a workout', () async {
    final prefs = await SharedPreferences.getInstance();

    await WorkoutPreferencesService.toggleFavorite(prefs, 'workout-1');
    await WorkoutPreferencesService.recordRecent(prefs, 'workout-1');
    await WorkoutPreferencesService.removeWorkout(prefs, 'workout-1');

    expect(await WorkoutPreferencesService.readFavorites(prefs), isEmpty);
    expect(await WorkoutPreferencesService.readRecent(prefs), isEmpty);
  });

  test(
    'keeps recent workouts unique and capped in newest-first order',
    () async {
      final prefs = await SharedPreferences.getInstance();

      for (var index = 0; index < 12; index++) {
        await WorkoutPreferencesService.recordRecent(
          prefs,
          'workout-$index',
          limit: 10,
        );
      }
      await WorkoutPreferencesService.recordRecent(prefs, 'workout-4');

      expect(await WorkoutPreferencesService.readRecent(prefs), [
        'workout-4',
        'workout-11',
        'workout-10',
        'workout-9',
        'workout-8',
        'workout-7',
        'workout-6',
        'workout-5',
        'workout-3',
        'workout-2',
      ]);
    },
  );
}
