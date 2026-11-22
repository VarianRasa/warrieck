import 'dart:io';

const maxDartFileLines = 1500;
const debtMarkers = <String>['TODO', 'FIXME', 'XXX'];
final debtMarkerPattern = RegExp(r'\b(TODO|FIXME|XXX)\b');
final generatedPathPattern = RegExp(
  r'(^|/)(\.dart_tool|build|coverage|output|varian-capture-build-o|\.firebase|\.playwright-cli)(/|$)',
);

void main() {
  final dartFiles = <File>[];
  for (final root in ['lib', 'test', 'tool']) {
    final directory = Directory(root);
    if (!directory.existsSync()) continue;
    for (final entity in directory.listSync(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final normalizedPath = entity.path.replaceAll('\\', '/');
      if (generatedPathPattern.hasMatch(normalizedPath)) continue;
      dartFiles.add(entity);
    }
  }

  var hasError = false;
  for (final file in dartFiles) {
    final relativePath = file.path.replaceAll('\\', '/');
    final lines = file.readAsLinesSync();
    if (lines.length > maxDartFileLines) {
      stderr.writeln(
        '$relativePath has ${lines.length} lines; maximum is $maxDartFileLines.',
      );
      hasError = true;
    }

    if (!relativePath.startsWith('lib/')) continue;
    for (var index = 0; index < lines.length; index++) {
      final match = debtMarkerPattern.firstMatch(lines[index]);
      if (match == null) continue;
      final marker = match.group(1)!;
      final markerWithOwner = RegExp(
        '\\b$marker\\(([^)]+)\\)',
      ).firstMatch(lines[index]);
      final markerWithIssue =
          markerWithOwner != null &&
          RegExp(
            r'#[0-9]+|[A-Z][A-Z0-9]+-[0-9]+',
          ).hasMatch(markerWithOwner.group(1)!);
      if (!markerWithIssue) {
        stderr.writeln(
          '$relativePath:${index + 1}: $marker marker must include an issue, '
          'for example $marker(PROJECT-123).',
        );
        hasError = true;
      }
    }
  }

  stdout.writeln(
    'Checked ${dartFiles.length} Dart files; maximum file size '
    '$maxDartFileLines lines; debt markers require issue references.',
  );
  if (hasError) exitCode = 1;
}
