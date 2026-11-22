import 'package:flutter_test/flutter_test.dart';
import '../tool/coverage_threshold.dart';

void main() {
  test('counts only executable lines from non-generated app Dart files', () {
    const report = '''
SF:lib/feature.dart
DA:1,1
DA:2,0
end_of_record
SF:test/feature_test.dart
DA:1,0
end_of_record
SF:lib/generated.g.dart
DA:1,0
end_of_record
SF:lib/firebase_options.dart
DA:1,0
end_of_record
''';

    final summary = parseLcovCoverage(report);

    expect(summary.coveredLines, 1);
    expect(summary.totalLines, 2);
    expect(summary.percent, 50);
  });

  test('does not meet a threshold when coverage is below it', () {
    const report = '''
SF:lib/feature.dart
DA:1,1
DA:2,0
end_of_record
''';

    expect(parseLcovCoverage(report).meetsThreshold(60), isFalse);
  });

  test('empty reports do not pass a coverage threshold', () {
    expect(parseLcovCoverage('').meetsThreshold(0), isFalse);
  });
}
