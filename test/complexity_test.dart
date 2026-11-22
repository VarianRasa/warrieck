import 'package:flutter_test/flutter_test.dart';
import '../tool/check_complexity.dart';

void main() {
  test('simple functions start at a complexity of one', () {
    final results = analyzeDartComplexity('int steady() => 1;');

    expect(results, hasLength(1));
    expect(results.single.name, 'steady');
    expect(results.single.complexity, 1);
  });

  test('branches and short-circuit operators increase complexity', () {
    const source = '''
      int choose(bool first, bool second) {
        if (first && second) return 1;
        return first || second ? 2 : 0;
      }
    ''';

    final result = analyzeDartComplexity(source).single;

    expect(result.name, 'choose');
    expect(result.complexity, 5);
  });

  test('switch cases and nested functions are counted independently', () {
    const source = '''
      int outer(int value) {
        int nested(bool enabled) => enabled ? 1 : 0;
        switch (value) {
          case 1:
            return nested(true);
          case 2:
            return nested(false);
          default:
            return nested(value > 0);
        }
      }
    ''';

    final results = analyzeDartComplexity(source);
    final outer = results.singleWhere((result) => result.name == 'outer');
    final nested = results.singleWhere((result) => result.name == 'nested');

    expect(outer.complexity, 3);
    expect(nested.complexity, 2);
  });
}
