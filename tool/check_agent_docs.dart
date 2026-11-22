import 'dart:io';

const requiredAgentGuideContent = <String>[
  'flutter pub get',
  'dart format --output=none --set-exit-if-changed lib test tool',
  'flutter analyze',
  'flutter test --concurrency=4',
  'flutter run -d chrome',
  'Interactive browser QA',
  'Conventions',
];

List<String> findMissingAgentGuideContent(String content) =>
    requiredAgentGuideContent
        .where((required) => !content.contains(required))
        .toList(growable: false);

void main() {
  final guide = File('AGENTS.md');
  if (!guide.existsSync()) {
    stderr.writeln('AGENTS.md is missing.');
    exitCode = 1;
    return;
  }

  final missing = findMissingAgentGuideContent(guide.readAsStringSync());
  if (missing.isNotEmpty) {
    stderr.writeln(
      'AGENTS.md is missing required guidance: ${missing.join(', ')}',
    );
    exitCode = 1;
    return;
  }

  stdout.writeln(
    'AGENTS.md contains required setup, QA, and convention guidance.',
  );
}
