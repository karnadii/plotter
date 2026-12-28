import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Large, deterministic test suite for the Desmos-style list expander.
///
/// Covers the documented example, many bodies/bounds/steps, plain lists,
/// whitespace tolerance, whole-word substitution, the 1000-element cap, and a
/// broad set of malformed inputs that must fail soft without throwing.
void main() {
  /// Independent integer-range oracle (no call into the implementation).
  List<String> integers(int start, int end, [int step = 1]) {
    final out = <String>[];
    if (step == 0) return out;
    for (var v = start; step > 0 ? v <= end : v >= end; v += step) {
      out.add('$v');
    }
    return out;
  }

  /// Substitutes whole-word occurrences of [variable] in [body]. A negative
  /// value gets brackets, unless it is the whole body.
  List<String> expected(String body, String variable, List<String> values) {
    final pattern = RegExp(
      '(?<![A-Za-z0-9_])${RegExp.escape(variable)}(?![A-Za-z0-9_])',
    );
    return [
      for (final value in values)
        body.replaceAllMapped(
          pattern,
          (_) => value.startsWith('-') && body != variable ? '($value)' : value,
        ),
    ];
  }

  group('documented example and explicit cases', () {
    const cases = <({String input, List<String> output})>[
      (input: '[k^2 for k=1..4]', output: ['1^2', '2^2', '3^2', '4^2']),
      (input: '[k for k=1..5]', output: ['1', '2', '3', '4', '5']),
      (input: '[k for k=0..0]', output: ['0']),
      (input: '[k for k=3..1]', output: []),
      (input: '[k for k=4..1 step -1]', output: ['4', '3', '2', '1']),
      (
        input: '[k for k=0..10 step 2]',
        output: ['0', '2', '4', '6', '8', '10'],
      ),
      (input: '[k for k=1..10 step 3]', output: ['1', '4', '7', '10']),
      (input: '[k for k=-3..-1]', output: ['-3', '-2', '-1']),
      (input: '[k for k=-2..2 step 1]', output: ['-2', '-1', '0', '1', '2']),
      (input: '[k for k=2..-2 step -2]', output: ['2', '0', '-2']),
      (input: '[x for x=0.5..1.5 step 0.5]', output: ['0.5', '1', '1.5']),
      (
        input: '[x for x=1..2 step 0.25]',
        output: ['1', '1.25', '1.5', '1.75', '2'],
      ),
      (input: '[k^2 for k=1..4 step 2]', output: ['1^2', '3^2']),
      (
        input: '[ (k+1)*(k-1) for k=1..3 ]',
        output: ['(1+1)*(1-1)', '(2+1)*(2-1)', '(3+1)*(3-1)'],
      ),
      (input: '[sin(k) for k=0..2]', output: ['sin(0)', 'sin(1)', 'sin(2)']),
      (input: '[k/k for k=1..3]', output: ['1/1', '2/2', '3/3']),
      (input: '[1, 2, 3]', output: ['1', '2', '3']),
      (input: '[]', output: []),
      (input: '[  7  ,  -2 , 3.5 ]', output: ['7', '-2', '3.5']),
      (input: '[sin(0), cos(1)]', output: ['sin(0)', 'cos(1)']),
      (input: '[[1,2],[3,4]]', output: ['[1,2]', '[3,4]']),
      (input: '[ k^2  for  k = 1 .. 4 ]', output: ['1^2', '2^2', '3^2', '4^2']),
      (input: '[\tk\tfor\tk\t=\t1\t..\t3\t]', output: ['1', '2', '3']),
      (input: '[n^2 for n=1..3]', output: ['1^2', '2^2', '3^2']),
      (input: '[x*2 for x=0..3]', output: ['0*2', '1*2', '2*2', '3*2']),
      (input: '[k for k=0..5 STEP 2]', output: ['0', '2', '4']),
      (input: '[k for k=5..0 Step -1]', output: ['5', '4', '3', '2', '1', '0']),
      (input: '[k for k=1..4 step 1]', output: ['1', '2', '3', '4']),
      (input: '[k+kk for k=1..3]', output: ['1+kk', '2+kk', '3+kk']),
      (input: '[kk for k=1..2]', output: ['kk', 'kk']),
      (input: '[(k) for k=1..2]', output: ['(1)', '(2)']),
      (input: '[k^2 for k=1..1]', output: ['1^2']),
      (input: '[k for k=0..-1]', output: []),
      (input: '[k for k=-1..0 step 0.5]', output: ['-1', '-0.5', '0']),
      (input: '[k for k=0..1 step 0.3]', output: ['0', '0.3', '0.6', '0.9']),
      (input: '[k for k=10..1 step -3]', output: ['10', '7', '4', '1']),
      (
        input: '[k^2+2*k+1 for k=0..2]',
        output: ['0^2+2*0+1', '1^2+2*1+1', '2^2+2*2+1'],
      ),
      (input: '[abc for k=1..2]', output: ['abc', 'abc']),
      (input: '[k for k=1.0..3.0]', output: ['1', '2', '3']),
      (input: '[k for k=1..3 step 1.0]', output: ['1', '2', '3']),
    ];
    for (var i = 0; i < cases.length; i++) {
      test('explicit case $i: ${cases[i].input}', () {
        expect(
          ExpressionParser.expandListComprehension(cases[i].input),
          cases[i].output,
        );
      });
    }
  });

  group('fail-soft on malformed input', () {
    const malformed = <String>[
      '',
      'not a list',
      '{1,2,3}',
      '(1,2,3)',
      '[1,2',
      '1,2]',
      '[1,2] extra',
      '[[1,2]',
      '[k for k=1]',
      '[k for k=1..2..3]',
      '[k for k=a..3]',
      '[k for k=1..b]',
      '[k for=1..3]',
      '[for k=1..3]',
      '[k for k=1..3 step 0]',
      '[k for k=1..3 step -0]',
      '[k for k=NaN..3]',
      '[k for k=1..Infinity]',
      '[k for k=1..3 step NaN]',
      '[k for k=1..3 step Infinity]',
      '[k for k=1..3 step abc]',
      '[k for 1k=1..3]',
      '[k for k..=1..3]',
      '[k for k=..3]',
      '[k for k=1..]',
      '[k for k=1..3 step]',
      '[k for k=1..3 for j=1..2]',
      '  garbage  ',
      '[k for k=1..4',
      '[] extra',
      '[k for k=1..2 step 1 extra]',
    ];
    for (var i = 0; i < malformed.length; i++) {
      test('malformed $i stays unchanged: ${malformed[i]}', () {
        expect(ExpressionParser.expandListComprehension(malformed[i]), [
          malformed[i],
        ]);
      });
    }
  });

  group('variable names and bounds', () {
    final variables = ['k', 'n', 'x', 'i', 't'];
    final ranges = <({int start, int end})>[
      (start: 1, end: 3),
      (start: -2, end: 1),
      (start: 0, end: 4),
      (start: 2, end: 5),
      (start: -1, end: -1),
      (start: 3, end: 1),
    ];
    var index = 0;
    for (final variable in variables) {
      for (final range in ranges) {
        test(
          'var $variable range ${range.start}..${range.end} (case $index)',
          () {
            final input =
                '[$variable^2 for $variable=${range.start}..${range.end}]';
            final values = integers(
              range.start,
              range.end,
            ).map((v) => v.startsWith('-') ? '($v)^2' : '$v^2').toList();
            expect(ExpressionParser.expandListComprehension(input), values);
          },
        );
        index++;
      }
    }
  });

  group('integer steps', () {
    final steps = [1, 2, 3, 4, 5, -1, -2, -3, -4, -5];
    final ranges = <({int start, int end})>[
      (start: 0, end: 12),
      (start: -6, end: 6),
      (start: 10, end: -10),
    ];
    var index = 0;
    for (final step in steps) {
      for (final range in ranges) {
        test('step $step range ${range.start}..${range.end} (case $index)', () {
          final input = '[k for k=${range.start}..${range.end} step $step]';
          expect(
            ExpressionParser.expandListComprehension(input),
            integers(range.start, range.end, step),
          );
        });
        index++;
      }
    }
  });

  group('many bodies', () {
    final bodies = [
      'k',
      'k^2',
      'k+1',
      '2*k',
      'k-3',
      'k^3',
      '(k+1)',
      'k/(k+1)',
      'sqrt(k)',
      'abs(k-2)',
    ];
    final ranges = <({int start, int end})>[
      (start: 1, end: 4),
      (start: -2, end: 2),
    ];
    var index = 0;
    for (final body in bodies) {
      for (final range in ranges) {
        test(
          'body "$body" range ${range.start}..${range.end} (case $index)',
          () {
            final input = '[$body for k=${range.start}..${range.end}]';
            expect(
              ExpressionParser.expandListComprehension(input),
              expected(body, 'k', integers(range.start, range.end)),
            );
          },
        );
        index++;
      }
    }
  });

  group('whitespace tolerance', () {
    final variants = [
      '[k^2 for k=1..4]',
      '[ k^2 for k=1..4 ]',
      '[k^2  for  k=1..4]',
      '[k^2 for k = 1..4]',
      '[k^2 for k= 1..4]',
      '[k^2 for k=1 ..4]',
      '[k^2 for k=1.. 4]',
      '[k^2 for k=1 .. 4]',
      '[\tk^2\tfor\tk\t=\t1\t..\t4\t]',
      '[ k^2 for k = 1 .. 4 ]',
      '[k^2\nfor\nk=1..4]',
      ' [k^2 for k=1..4] ',
      '[k^2 for k=01..04]',
      '[k^2 for k=1.0..4.0]',
      '[k^2 for k=1..4 step 1]',
      '[k^2 for k=1..4 STEP 1]',
      '[k^2 for k=1..4 Step 1]',
      '[ k^2  for  k = 1 .. 4  step  1 ]',
      '[k^2 for k=1..4 step 01]',
      '[k^2 for k=1..4 step 1.0]',
    ];
    for (var i = 0; i < variants.length; i++) {
      test('whitespace variant $i', () {
        expect(ExpressionParser.expandListComprehension(variants[i]), [
          '1^2',
          '2^2',
          '3^2',
          '4^2',
        ]);
      });
    }
  });

  group('runaway ranges are capped', () {
    final runaway = [
      '[k for k=1..100000]',
      '[k for k=0..999999]',
      '[k for k=1..1000000 step 2]',
      '[k for k=-500000..500000]',
      '[k for k=100000..1 step -1]',
      '[k for k=0..1 step 0.000001]',
      '[k for k=0..1e12 step 1e9]',
      '[k for k=1..100000 step 0.5]',
      '[k for k=-1..-100000 step -1]',
      '[k for k=0..1000 step 0.001]',
    ];
    for (var i = 0; i < runaway.length; i++) {
      test('cap case $i: ${runaway[i]}', () {
        expect(
          ExpressionParser.expandListComprehension(runaway[i]),
          hasLength(1000),
        );
      });
    }
  });

  group('the formulas mean what the list says', () {
    List<double> values(String list, {double x = 0}) => [
      for (final formula in ExpressionParser.expandListComprehension(list))
        MathParser().evaluate(formula, x),
    ];

    test('negative values keep their sign under a power', () {
      expect(values('[k^2 for k=-2..2]'), [4, 1, 0, 1, 4]);
      expect(values('[x-k for k=-1..1]', x: 5), [6, 5, 4]);
    });

    test('a number or a name next to the variable multiplies', () {
      expect(values('[2k for k=1..3]'), [2, 4, 6]);
      expect(values('[1.5k+1 for k=-2..0]'), [-2, -0.5, 1]);
      expect(values('[2 k for k=1..2]'), [2, 4]);
      expect(values('[k x for k=1..2]', x: 3), [3, 6]);
      expect(values('[k k for k=2..3]'), [4, 9]);
      expect(ExpressionParser.expandListComprehension('[a2k for k=1..1]'), [
        'a2k',
      ]);
    });

    test('a decimal step reaches the end', () {
      expect(values('[k for k=0..0.3 step 0.1]'), [0, 0.1, 0.2, 0.3]);
      expect(values('[k for k=0.3..0 step -0.1]'), [0.3, 0.2, 0.1, 0]);
      expect(values('[k for k=-0.3..0 step 0.1]'), [-0.3, -0.2, -0.1, 0]);
      expect(values('[k for k=0..1 step 0.1]'), hasLength(11));
    });

    test('tiny values are not rounded to zero', () {
      expect(values('[k for k=0..3e-12 step 1e-12]'), [
        0,
        closeTo(1e-12, 1e-20),
        closeTo(2e-12, 1e-20),
        closeTo(3e-12, 1e-20),
      ]);
    });

    test('a range too long to count is capped', () {
      expect(values('[k for k=0..1e308 step 1e-10]'), hasLength(1000));
    });
  });

  group('whole-word substitution', () {
    final bodies = [
      'k',
      'kk',
      'k_k',
      'k1',
      'ak',
      'k*a',
      'sin(k)',
      'cos(k^2)',
      '(k+1)*(k-1)',
      'k/2',
      'k.k',
      'f(k, k)',
      'k + kk + k2',
      'k[1]',
      '{k}',
      'abs(k)',
      'k^k',
    ];
    for (var i = 0; i < bodies.length; i++) {
      test('substitution body $i: ${bodies[i]}', () {
        expect(
          ExpressionParser.expandListComprehension('[${bodies[i]} for k=1..2]'),
          expected(bodies[i], 'k', ['1', '2']),
        );
      });
    }
  });

  group('numeric formatting', () {
    const values = <({String input, String output})>[
      (input: '0', output: '0'),
      (input: '-0', output: '0'),
      (input: '0.5', output: '0.5'),
      (input: '-0.5', output: '-0.5'),
      (input: '1.25', output: '1.25'),
      (input: '10', output: '10'),
      (input: '-10', output: '-10'),
      (input: '1e3', output: '1000'),
      (input: '1e-3', output: '0.001'),
      (input: '3.141592653589793', output: '3.1415926536'),
      (input: '0.1', output: '0.1'),
      (input: '1.0000000001', output: '1.0000000001'),
      (input: '1000000', output: '1000000'),
      (input: '2.5', output: '2.5'),
      (input: '-7.25', output: '-7.25'),
      (input: '0.0000000001', output: '0.0000000001'),
      (input: '1.5', output: '1.5'),
      (input: '99', output: '99'),
      (input: '-99', output: '-99'),
      (input: '0.3333333333', output: '0.3333333333'),
    ];
    for (var i = 0; i < values.length; i++) {
      test('format $i: ${values[i].input}', () {
        expect(
          ExpressionParser.expandListComprehension(
            '[k for k=${values[i].input}..${values[i].input}]',
          ),
          [values[i].output],
        );
      });
    }
  });

  group('plain list variations', () {
    const lists = <({String input, List<String> output})>[
      (input: '[1,2,3]', output: ['1', '2', '3']),
      (input: '[a, b, c]', output: ['a', 'b', 'c']),
      (input: '[  , 1, , 2  ]', output: ['1', '2']),
      (input: '[,]', output: []),
      (input: '[1]', output: ['1']),
      (input: '[1,]', output: ['1']),
      (input: '[1,2,]', output: ['1', '2']),
      (input: '[(1+2), (3+4)]', output: ['(1+2)', '(3+4)']),
      (input: '[f(1,2), g(3,4)]', output: ['f(1,2)', 'g(3,4)']),
      (input: '[x^2, y^2]', output: ['x^2', 'y^2']),
      (input: '[[1],[2]]', output: ['[1]', '[2]']),
      (input: '[{a:1},{b:2}]', output: ['{a:1}', '{b:2}']),
      (input: '[1, [2,3], 4]', output: ['1', '[2,3]', '4']),
      (input: '["a","b"]', output: ['"a"', '"b"']),
      (input: '[true, false]', output: ['true', 'false']),
      (input: '[  ]', output: []),
      (input: '[a,]', output: ['a']),
      (input: '[a,,b]', output: ['a', 'b']),
      (input: '[1+2*3]', output: ['1+2*3']),
      (input: '[sqrt(4), pi]', output: ['sqrt(4)', 'pi']),
    ];
    for (var i = 0; i < lists.length; i++) {
      test('plain list $i: ${lists[i].input}', () {
        expect(
          ExpressionParser.expandListComprehension(lists[i].input),
          lists[i].output,
        );
      });
    }
  });
}
