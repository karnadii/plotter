// Desmos-style curly-brace piecewise expressions. The parser lowers each
// `{condition: value; ...; default}` form to a PiecewiseParsedExpression whose
// first matching branch wins; these tests pin the numeric contract across a
// dense grid of thresholds and sample points, plus adversarial syntax.
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

double _expected(double x, double threshold) => x < threshold ? -x : x * x;

void main() {
  final parser = MathParser();

  // Dense sweep of two-branch piecewise forms over thresholds and samples.
  for (var ti = -6; ti <= 6; ti++) {
    final threshold = ti / 2.0;
    for (var xi = -8; xi <= 8; xi++) {
      final x = xi / 2.0;
      final expression = '{x < $threshold: -x; x >= $threshold: x^2}';
      test('piecewise $expression at x=$x', () {
        expect(
          parser.evaluate(expression, x),
          closeTo(_expected(x, threshold), 1e-12),
        );
      });
    }
  }

  // Hand-written edge / adversarial cases.
  final cases = <({String expression, double x, double expected})>[
    (expression: '{x < 0: -x; x >= 0: x}', x: -2, expected: 2),
    (expression: '{x < 0: -x; x >= 0: x}', x: 2, expected: 2),
    (expression: '{x <= 0: 0; x > 0: 1}', x: 0, expected: 0),
    (expression: '{x <= 0: 0; x > 0: 1}', x: 0.0001, expected: 1),
    (expression: '{x == 0: 5; 1}', x: 0, expected: 5),
    (expression: '{x == 0: 5; 1}', x: 3, expected: 1),
    (expression: '{x != 0: 1/x; 0}', x: 4, expected: 0.25),
    (expression: '{x != 0: 1/x; 0}', x: 0, expected: 0),
    (expression: '{x > 1: sin(x)}', x: 2, expected: 0.9092974268256817),
    (expression: '{x > 1: sin(x)}', x: 0.5, expected: double.nan),
    (expression: '{x >= 2: x^2; x < 2: x+1}', x: 2, expected: 4),
    (expression: '{x >= 2: x^2; x < 2: x+1}', x: 1, expected: 2),
    (expression: '{0 < x: x} ', x: -1, expected: double.nan),
    (expression: '{0 < x: x} ', x: 1, expected: 1),
    (expression: '{abs(x) < 1: x; 10}', x: 0.5, expected: 0.5),
    (expression: '{abs(x) < 1: x; 10}', x: 2, expected: 10),
    (expression: '{x < -1: 1; x < 0: 2; 3}', x: -2, expected: 1),
    (expression: '{x < -1: 1; x < 0: 2; 3}', x: -0.5, expected: 2),
    (expression: '{x < -1: 1; x < 0: 2; 3}', x: 1, expected: 3),
  ];
  for (final c in cases) {
    test('piecewise "${c.expression}" at x=${c.x}', () {
      final value = parser.evaluate(c.expression, c.x);
      if (c.expected.isNaN) {
        expect(value.isNaN, isTrue);
      } else {
        expect(value, closeTo(c.expected, 1e-12));
      }
    });
  }

  test('malformed chained condition fails soft without throwing', () {
    expect(() => parser.evaluate('{1 < x < 2: x; 0}', 1.5), returnsNormally);
  });

  test('unparseable branch never throws', () {
    expect(() => parser.evaluate('{x < 0: @@@; 1}', -1), returnsNormally);
  });
}
