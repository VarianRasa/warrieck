import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warrieck/services/backup_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'exports local records and restores them through a versioned envelope',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(workoutStorageKey, [
        jsonEncode({'id': 'workout-1', 'name': 'WOD'}),
      ]);
      await prefs.setBool('dark_mode', true);

      const service = BackupService();
      final encoded = await service.exportJson(preferences: prefs);
      final envelope = BackupEnvelope.fromJson(jsonDecode(encoded));

      expect(envelope.version, 1);
      expect(envelope.workouts.single['id'], 'workout-1');

      await prefs.setStringList(workoutStorageKey, [
        jsonEncode({'id': 'other'}),
      ]);
      await service.restoreJson(encoded, preferences: prefs);

      expect(prefs.getStringList(workoutStorageKey), [
        jsonEncode({'id': 'workout-1', 'name': 'WOD'}),
      ]);
      expect(prefs.getBool('dark_mode'), isTrue);
    },
  );

  test('rejects invalid backup before mutating local storage', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(workoutStorageKey, ['original']);
    const service = BackupService();

    expect(
      () => service.restoreJson(
        jsonEncode({
          'format': 'warrieck-backup',
          'version': 999,
          'exportedAt': DateTime.now().toIso8601String(),
          'workouts': [],
          'savedTimers': [],
          'history': [],
          'settings': {},
        }),
        preferences: prefs,
      ),
      throwsA(isA<BackupValidationException>()),
    );
    expect(prefs.getStringList(workoutStorageKey), ['original']);
  });

  test('validates the complete envelope before restore confirmation', () {
    const service = BackupService();

    expect(
      () => service.validateJson(
        jsonEncode({
          'format': 'warrieck-backup',
          'version': 1,
          'exportedAt': DateTime.now().toIso8601String(),
          'workouts': [
            {'name': 'missing id'},
          ],
          'savedTimers': [],
          'history': [],
          'settings': {},
        }),
      ),
      throwsA(isA<BackupValidationException>()),
    );
  });

  test('rejects unsupported settings', () {
    expect(
      () => BackupEnvelope.fromJson({
        'format': 'warrieck-backup',
        'version': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'workouts': [],
        'savedTimers': [],
        'history': [],
        'settings': {'secret': 'should not restore'},
      }),
      throwsA(isA<BackupValidationException>()),
    );
  });

  test(
    'rejects duplicate records, tombstone overlap, and unknown retention IDs',
    () {
      const service = BackupService();
      Map<String, dynamic> backup({
        List<Map<String, dynamic>> workouts = const [],
        Map<String, dynamic> tombstones = const {},
        Map<String, dynamic> retention = const {},
      }) {
        return {
          'format': 'warrieck-backup',
          'version': 1,
          'exportedAt': DateTime.now().toIso8601String(),
          'workouts': workouts,
          'savedTimers': [],
          'history': [],
          'settings': {},
          'tombstones': tombstones,
          'retention': retention,
        };
      }

      expect(
        () => service.validateJson(
          jsonEncode(
            backup(
              workouts: [
                {'id': 'workout-1'},
                {'id': 'workout-1'},
              ],
            ),
          ),
        ),
        throwsA(isA<BackupValidationException>()),
      );
      expect(
        () => service.validateJson(
          jsonEncode(
            backup(
              workouts: const [
                {'id': 'workout-1'},
              ],
              tombstones: const {
                'deleted_workouts': ['workout-1'],
              },
            ),
          ),
        ),
        throwsA(isA<BackupValidationException>()),
      );
      expect(
        () => service.validateJson(
          jsonEncode(
            backup(
              retention: const {
                favoriteWorkoutStorageKey: ['missing-workout'],
              },
            ),
          ),
        ),
        throwsA(isA<BackupValidationException>()),
      );
    },
  );
}
