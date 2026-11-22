import 'package:flutter_test/flutter_test.dart';
import 'package:warrieck/services/sync_reconciler.dart';

void main() {
  final older = DateTime.utc(2025, 1, 1);
  final newer = DateTime.utc(2025, 1, 2);

  group('SyncReconciler.mergeRecords', () {
    _Record record(String id, String value, DateTime? updatedAt) =>
        _Record(id: id, value: value, updatedAt: updatedAt);

    SyncRecordMergeResult<_Record> merge({
      List<_Record> local = const [],
      List<_Record> remote = const [],
      Set<String> pending = const {},
    }) => SyncReconciler.mergeRecords<_Record>(
      local: local,
      remote: remote,
      pendingIds: pending,
      idOf: (record) => record.id,
      updatedAtOf: (record) => record.updatedAt,
      jsonOf: (record) => {'id': record.id, 'value': record.value},
    );

    test('newer local record wins and records a conflict', () {
      final result = merge(
        local: [record('w1', 'local', newer)],
        remote: [record('w1', 'remote', older)],
      );

      expect(result.records.single.value, 'local');
      expect(result.conflicts.single.chosenSource, SyncMergeSource.local);
    });

    test('newer remote record wins', () {
      final result = merge(
        local: [record('w1', 'local', older)],
        remote: [record('w1', 'remote', newer)],
      );

      expect(result.records.single.value, 'remote');
      expect(result.conflicts.single.chosenSource, SyncMergeSource.remote);
    });

    test('pending local record wins regardless of timestamp', () {
      final result = merge(
        local: [record('w1', 'local', older)],
        remote: [record('w1', 'remote', newer)],
        pending: {'w1'},
      );

      expect(result.records.single.value, 'local');
    });

    test('equal timestamps choose local deterministically', () {
      final result = merge(
        local: [record('w1', 'local', newer)],
        remote: [record('w1', 'remote', newer)],
      );

      expect(result.records.single.value, 'local');
      expect(result.conflicts.single.chosenSource, SyncMergeSource.local);
    });

    test('legacy missing remote timestamp does not beat timestamped local', () {
      final result = merge(
        local: [record('w1', 'local', newer)],
        remote: [record('w1', 'legacy remote', null)],
      );

      expect(result.records.single.value, 'local');
    });

    test('identical records do not record a conflict', () {
      final result = merge(
        local: [record('w1', 'same', newer)],
        remote: [record('w1', 'same', older)],
      );

      expect(result.records.single.value, 'same');
      expect(result.conflicts, isEmpty);
    });

    test('records are sorted and duplicate ID selection is deterministic', () {
      final first = record('w2', 'z', newer);
      final second = record('w2', 'a', newer);
      final forward = merge(
        local: [record('w3', 'three', newer), first, second],
      );
      final reverse = merge(
        local: [second, first, record('w3', 'three', newer)],
      );

      expect(forward.records.map((item) => item.id), ['w2', 'w3']);
      expect(forward.records.map((item) => item.value), ['a', 'three']);
      expect(
        reverse.records.map((item) => item.value),
        forward.records.map((item) => item.value),
      );
    });
  });

  group('SyncReconciler.mergeSettings', () {
    test(
      'chooses newer value, honors pending keys, and preserves one-sided keys',
      () {
        final result = SyncReconciler.mergeSettings(
          localValues: {'dark_mode': false, 'reminder_enabled': false},
          localTimes: {'dark_mode': older, 'reminder_enabled': older},
          remoteValues: {'dark_mode': true, 'keep_screen_on': true},
          remoteTimes: {'dark_mode': newer, 'keep_screen_on': newer},
          pendingKeys: {'reminder_enabled'},
        );

        expect(result.values, {
          'dark_mode': true,
          'keep_screen_on': true,
          'reminder_enabled': false,
        });
        expect(result.updatedAtByKey['dark_mode'], newer);
        expect(result.conflicts.map((conflict) => conflict.recordId), [
          'dark_mode',
        ]);
        expect(result.conflicts.single.chosenSource, SyncMergeSource.remote);
      },
    );

    test(
      'equal timestamps prefer local and identical values retain newest timestamp',
      () {
        final result = SyncReconciler.mergeSettings(
          localValues: {'dark_mode': false, 'keep_screen_on': true},
          localTimes: {'dark_mode': newer, 'keep_screen_on': older},
          remoteValues: {'dark_mode': true, 'keep_screen_on': true},
          remoteTimes: {'dark_mode': newer, 'keep_screen_on': newer},
        );

        expect(result.values['dark_mode'], false);
        expect(result.updatedAtByKey['keep_screen_on'], newer);
        expect(result.conflicts.single.chosenSource, SyncMergeSource.local);
      },
    );
  });
}

class _Record {
  final String id;
  final String value;
  final DateTime? updatedAt;

  const _Record({
    required this.id,
    required this.value,
    required this.updatedAt,
  });
}
