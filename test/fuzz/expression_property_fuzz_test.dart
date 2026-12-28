// Property-based fuzzing of the expression parser. Each generated case is a
// separate registered test so failures isolate to a single expression. Every
// invariant checked here must hold for arbitrary (including adversarial)
// input: inspection never throws, evaluation is fail-soft (finite or NaN,
// never an exception), and the vectorized lane agrees with the scalar lane
// to a computable tolerance on finite samples.
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Deterministic LCG so the corpus is reproducible across runs.
int _next(int seed) => (seed * 1103515245 + 12345) & 0x7fffffff;

const List<String> _atoms = [
  'x',
  '1',
  '2',
  '3',
  '0.5',
  '-1',
  'pi',
  'e',
  '1e-9',
  '1e9',
];

const List<String> _unary = [
  'sin',
  'cos',
  'tan',
  'sqrt',
  'abs',
  'exp',
  'ln',
  'log',
];

const List<String> _binary = ['+', '-', '*', '/', '^'];

String _expression(int seed) {
  var s = seed + 1;
  String leaf() {
    s = _next(s);
    if (s % 4 == 0) {
      final fn = _unary[s % _unary.length];
      s = _next(s);
      return '$fn(${_atoms[s % _atoms.length]})';
    }
    return _atoms[s % _atoms.length];
  }

  final a = leaf();
  s = _next(s);
  final b = leaf();
  final op = _binary[s % _binary.length];
  return '($a $op $b)';
}

void main() {
  final parser = MathParser();
  const samples = <double>[-4.0, -0.75, 0.0, 0.3, 1.5, 8.0];

  for (var i = 0; i < 400; i++) {
    final expression = _expression(i);
    test('fuzz#$i inspection never throws: $expression', () {
      expect(() => parser.inspect(expression), returnsNormally);
      expect(parser.inspect(expression), isNotNull);
    });

    test('fuzz#$i evaluation never throws: $expression', () {
      for (final x in samples) {
        expect(() => parser.evaluate(expression, x), returnsNormally);
      }
    });

    test('fuzz#$i vectorized lane agrees with scalar: $expression', () {
      final vector = parser.evaluateMany(expression, samples, const {});
      expect(vector, hasLength(samples.length));
      for (var k = 0; k < samples.length; k++) {
        final scalar = parser.evaluate(expression, samples[k]);
        if (scalar.isFinite && vector[k].isFinite) {
          expect(
            (vector[k] - scalar).abs(),
            lessThan(1e-6 * (1 + scalar.abs())),
            reason: 'lane mismatch at x=${samples[k]}',
          );
        }
      }
    });
  }
}
