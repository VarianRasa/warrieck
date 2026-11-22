import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warrieck/providers/sync_status_provider.dart';
import 'package:warrieck/services/backend_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('reports local-only state when Firebase is unavailable', () async {
    final notifier = SyncStatusNotifier(BackendService(), autoRefresh: false);

    final synced = await notifier.syncNow();

    expect(synced, isFalse);
    expect(notifier.state.backendAvailable, isFalse);
    expect(notifier.state.lastError, isNotNull);
    notifier.dispose();
  });
}
