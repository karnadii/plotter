import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:math_expressions/math_expressions.dart' as other;
import 'package:plotter/plotter.dart';

/// Compares [MathParser] with the independent parser of `math_expressions` on
/// random formulas that both understand.
void main() {
  test('agrees with math_expressions', () {
    final random = math.Random(20261227);
    final parser = MathParser();
    final grammar = other.GrammarParser();
    final x = other.Variable('x');
    final a = other.Variable('a');

    String formula(int depth) {
      if (depth == 0 || random.nextInt(6) == 0) {
        return const ['x', 'a', '2', '3', '0.5', '1.25', 'pi'][random.nextInt(
          7,
        )];
      }
      String part() => formula(depth - 1);
      return switch (random.nextInt(10)) {
        0 || 1 => '${part()} + ${part()}',
        2 || 3 => '${part()} - ${part()}',
        4 || 5 => '(${part()})*(${part()})',
        6 => '(${part()})/(${part()})',
        7 => '(${part()})^${random.nextInt(4)}',
        8 => '-(${part()})',
        _ =>
          '${const ['sin', 'cos', 'sqrt', 'abs', 'ln', 'arctan', 'floor'][random.nextInt(7)]}(${part()})',
      };
    }

    var compared = 0;
    for (var i = 0; i < 3000; i++) {
      final text = formula(4);
      final tree = grammar.parse(text);
      for (final (vx, va) in const [(0.7, 2.0), (-1.3, 0.5), (4.0, -3.0)]) {
        double expected;
        try {
          final context = other.ContextModel()
            ..bindVariable(x, other.Number(vx))
            ..bindVariable(a, other.Number(va));
          expected = other.RealEvaluator(context).evaluate(tree).toDouble();
        } catch (_) {
          continue; // Undefined there.
        }
        if (!expected.isFinite) continue;
        final actual = parser.evaluate(text, vx, {'a': va});
        expect(
          actual,
          closeTo(expected, expected.abs() * 1e-9 + 1e-9),
          reason: '$text at x=$vx, a=$va',
        );
        compared++;
      }
    }
    expect(compared, greaterThan(5000));
  });
}
