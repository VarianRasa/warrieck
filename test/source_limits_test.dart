import 'package:flutter_test/flutter_test.dart';
import '../tool/check_source_limits.dart';

void main() {
  test('source limits define a useful bounded file size', () {
    expect(maxDartFileLines, 1500);
  });

  test('tech-debt marker recognition covers TODO, FIXME, and XXX', () {
    expect(debtMarkers, containsAll(['TODO', 'FIXME', 'XXX']));
    expect(debtMarkerPattern.hasMatch('// TODO(PROJECT-123): remove'), isTrue);
    expect(debtMarkerPattern.hasMatch('// FIXME: clean up'), isTrue);
    expect(debtMarkerPattern.hasMatch('// XXX: temporary'), isTrue);
  });

  test('generated output is excluded from source checks', () {
    expect(generatedPathPattern.hasMatch('build/web/main.dart.js'), isTrue);
    expect(generatedPathPattern.hasMatch('lib/services/timer.dart'), isFalse);
  });
}
