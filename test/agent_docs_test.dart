import 'package:flutter_test/flutter_test.dart';
import '../tool/check_agent_docs.dart';

void main() {
  test(
    'agent guide contract includes setup, validation, QA, and conventions',
    () {
      final missing = findMissingAgentGuideContent('''
      flutter pub get
      dart format --output=none --set-exit-if-changed lib test tool
      flutter analyze
      flutter test --concurrency=4
      flutter run -d chrome
      Interactive browser QA
      Conventions
    ''');

      expect(missing, isEmpty);
    },
  );

  test('agent guide validation reports missing actionable guidance', () {
    final missing = findMissingAgentGuideContent('flutter pub get');

    expect(missing, contains('flutter analyze'));
    expect(missing, contains('Interactive browser QA'));
  });
}
