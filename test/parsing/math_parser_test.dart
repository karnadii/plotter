import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  final parser = MathParser();
  double at(double x, String formula, [Map<String, double> p = const {}]) =>
      parser.evaluate(formula, x, p);
  double value(String formula) => at(0, formula);
  String normal(String formula) => switch (parser.inspect(formula)) {
    ValidExpression(:final normalized) => normalized,
    InvalidExpression(:final message, :final offset) => '$message @$offset',
  };

  void check(Map<String, Object> cases, {double x = 0}) {
    for (final MapEntry(key: formula, value: expected) in cases.entries) {
      final matcher = expected is num
          ? (expected.isNaN
                ? isNaN
                : expected.isInfinite
                ? expected
                : closeTo(expected, expected.abs() * 1e-12 + 1e-13))
          : expected;
      expect(at(x, formula), matcher, reason: '$formula at $x');
    }
  }

  group('numbers and operators', () {
    test('numbers', () {
      check({
        '3': 3,
        '1.5': 1.5,
        '.5': 0.5,
        '2.': 2,
        '1e3': 1000,
        '1.5E-3': 0.0015,
        '2e+2': 200,
        'pi': math.pi,
        'π': math.pi,
        'e': math.e,
        '-infinity': double.negativeInfinity,
      });
    });

    test('precedence', () {
      check({
        '1+2*3': 7,
        '(1+2)*3': 9,
        '10-4-3': 3,
        '24/4/2': 3,
        '7 % 4 * 2': 6,
        '-2^2': -4,
        '(-2)^2': 4,
        '2^3^2': 512,
        '2^-1': 0.5,
        '2^-x^2': 0.0625,
        '2*-3': -6,
        '2--3': 5,
        '+4': 4,
        '3!^2': 36,
        '-3!': -6,
        '2^3!': 64,
      }, x: 2);
    });

    test('multiplication without a sign', () {
      check({
        '2x': 6,
        '2x^2': 18,
        '(x+1)(x-1)': 8,
        'x(x+1)': 12,
        '2(x+1)3': 24,
        '2 pi x': 6 * math.pi,
        '1/2x': 1.5,
        '2sin(x)cos(x)': math.sin(6),
        '(x)2': 6,
        '-2x': -6,
        'x x': 9,
      }, x: 3);
      expect(at(3, 'a(x+1)', {'a': 2}), 8);
      expect(at(3, 'k_1(x+1)', {'k_1': 2}), 8);
      expect(at(3, 'xy', {'y': 2}), isNaN, reason: 'xy is one name');
    });

    test('typed symbols', () {
      check({
        '2·x': 6,
        '2×x': 6,
        '6÷x': 2,
        'x−1': 2,
        'x²': 9,
        'x⁻¹': 1 / 3,
        'x¹⁰': 59049,
        '2x³': 54,
        '√(x+1)': 2,
        '√x+1': math.sqrt(3) + 1,
        '3√4': 6,
        'x≤3': 1,
        'x≥4': 0,
        'x≠3': 0,
      }, x: 3);
    });

    test('absolute values', () {
      check({
        '|x|': 3,
        '|x+1|': 2,
        '2|x|': 6,
        '|x||x|': 9,
        '|x|/x': -1,
        '||x|-5|': 2,
        '|2(|x|)|': 6,
      }, x: -3);
    });

    test('roots of negative numbers', () {
      check({
        'x^(1/3)': -2,
        'x^(2/3)': 4,
        'x^(-1/3)': -0.5,
        'cbrt(x)': -2,
        'nrt(3, x)': -2,
        'nrt(2, x)': double.nan,
        'x^(1/2)': double.nan,
        'x^0.5': double.nan,
        'x^-1': -0.125,
        'x^-2': 1 / 64,
      }, x: -8);
    });
  });

  group('functions', () {
    test('exact zeros and poles of the circle functions', () {
      check({
        'sin(pi)': 0,
        'cos(pi/2)': 0,
        'tan(pi)': 0,
        'tan(pi/2)': double.nan,
        '1/sin(3*pi)': double.infinity,
        'sec(0)': 1,
        'cot(pi/4)': 1,
      });
    });

    test('names without parentheses, powers and inverses', () {
      check({
        'sin x': math.sin(0.5),
        'sin 2x': math.sin(1),
        'sin x cos x': math.sin(0.5) * math.cos(0.5),
        'sin x + 1': math.sin(0.5) + 1,
        'ln x^2': math.log(0.25),
        'sin^2(x)': math.pow(math.sin(0.5), 2),
        'sin^2 x': math.pow(math.sin(0.5), 2),
        'sin²(x)+cos²(x)': 1,
        'sin^-1(x)': math.asin(0.5),
        'sin⁻¹(x)': math.asin(0.5),
        'arcsin(x)': math.asin(0.5),
        'Sin(x)': math.sin(0.5),
      }, x: 0.5);
    });

    test('hyperbolic functions, also far out', () {
      check({
        'sinh(1)': 1.1752011936438014,
        'cosh(1)': 1.5430806348152437,
        'tanh(1)': 0.7615941559557649,
        'tanh(800)': 1,
        'tanh(-800)': -1,
        'coth(800)': 1,
        'sech(800)': 0,
        'sinh(1e-9)': 1e-9,
        'asinh(1)': 0.881373587019543,
        'asinh(-1e9)': -21.416413017506358,
        'asinh(1e200)': 461.2101657793691,
        'acosh(2)': 1.3169578969248166,
        'atanh(0.5)': 0.5493061443340548,
        'atanh(-(0.5))': -0.5493061443340548,
        'acoth(2)': 0.5493061443340548,
        'asech(0.5)': 1.3169578969248166,
        'acsch(1)': 0.881373587019543,
      });
      check({
        '1/cosh(x)': 1 / 1.5430806348152437,
        '2/sech(x)': 2 * 1.5430806348152437,
        'exp(-x/5)*sin(3*x)': math.exp(-0.2) * math.sin(3),
        'atanh(x/2)': 0.5493061443340548,
        'asech(x/2)': 1.3169578969248166,
      }, x: 1);
    });

    test('logarithms', () {
      check({
        'log(e)': 1,
        'ln(e^3)': 3,
        'log(2, 8)': 3,
        'log10(1000)': 3,
        'log2(8)': 3,
        'exp(2)': math.exp(2),
        'log(0-1)': double.nan,
        'ln(0)': double.negativeInfinity,
      });
    });

    test('rounding and whole numbers', () {
      check({
        'floor(-1.5)': -2,
        'ceil(-1.5)': -1,
        'trunc(-1.5)': -1,
        'frac(1.25)': 0.25,
        'round(2.5)': 3,
        'round(3.14159, 2)': 3.14,
        'sign(-3)': -1,
        'sgn(0)': 0,
        'mod(-1, 3)': 2,
        '-1 % 3': 2,
        'min(3, 1, 2)': 1,
        'max(3, 1, 2)': 3,
        'clamp(5, 0, 1)': 1,
        'hypot(3, 4)': 5,
        'atan2(1, 1)': math.pi / 4,
        'gcd(12, 18)': 6,
        'gcd(12, 18, 27)': 3,
        'gcd(0, 0)': 0,
        'gcd(-12, 18)': 6,
        'gcd(1.5, 3)': double.nan,
        'gcd(gcd(12, 8), 6)': 2,
        'gcd(6, 4)^2 - gcd(6, 4)': 2,
        'lcm(4, 6)': 12,
        'lcm(gcd(3, 9), gcd(4, 6))': 6,
        'lcm(4.5, 2)': double.nan,
        'gcd(1/0, 4)': double.nan,
        'lcm(0, 3)': 0,
        'nCr(5, 2)': 10,
        'nCr(60, 30)': 118264581564861424.0,
        'nPr(5, 2)': 20,
        'floor(1/0)': double.infinity,
      });
    });

    test('factorial, gamma and erf', () {
      check({
        '0!': 1,
        '5!': 120,
        '170!': 7.257415615307994e306,
        '171!': double.infinity,
        '(0-1)!': double.nan,
        '0.5!': math.sqrt(math.pi) / 2,
        'gamma(0.5)': math.sqrt(math.pi),
        'gamma(-0.5)': -2 * math.sqrt(math.pi),
        'erf(1)': 0.8427007929497149,
        'erf(3)': 0.9999779095030014,
        'erf(-1)': -0.8427007929497149,
      });
      expect(at(1e300, 'x!'), double.infinity);
    });
  });

  group('conditions and cases', () {
    test('a condition is 1 or 0', () {
      check({
        'x > 1': 1,
        'x > 2': 0,
        'x >= 2': 1,
        'x == 2': 1,
        'x != 2': 0,
        '0 < x < 3': 1,
        '0 < x < 1': 0,
        'x > 0 and x < 1': 0,
        'x > 5 or x < 3': 1,
        'not x > 5': 1,
        '(x > 1)*5': 5,
        '1/0 > 5': 1,
        'ln(-x) > 5': 0,
      }, x: 2);
      expect(value('0.1+0.2 == 0.3'), 1);
      expect(value('0.1+0.2 <= 0.3'), 1);
    });

    test('cases', () {
      const formula = '{x < 0: -x; x < 2: 10; 20}';
      expect(
        [
          for (final x in [-3.0, 1.0, 5.0]) at(x, formula),
        ],
        [3, 10, 20],
      );
      check({
        '{1 < x < 2: 1; 0}': 0,
        '{1 < x < 4: 1, 0}': 1,
        '2{x > 0: x; 0} + 1': 7,
        '{x > 5: 1}': double.nan,
        '{x > 0: {x > 2: 1; 2}; 3}': 1,
        'x^2 {x > 0}': 9,
        'x^2 {x < 0}': double.nan,
        '{5}': 5,
        '{x > 5: 1; else: 7}': 7,
        '{ x > 5 : 1 ; x > 4 : 2 ; default : 8 }': 8,
        '3**2': 9,
        '{x < ∞: 6; 0}': 6,
        'nthroot(3, 27)': 3,
        'if(x > 2, 1, 0)': 1,
        '{ln(-x) > 0: 1; 2}': 2,
      }, x: 3);
    });
  });

  group('calculus', () {
    test('derivatives are exact', () {
      final cases = <String, double Function(double x)>{
        'x^3': (x) => 3 * x * x,
        'sin(2x)': (x) => 2 * math.cos(2 * x),
        'x*exp(-x)': (x) => (1 - x) * math.exp(-x),
        'ln(x)/x': (x) => (1 - math.log(x)) / (x * x),
        'x^x': (x) => math.pow(x, x) * (math.log(x) + 1),
        'x^(1/3)': (x) => math.pow(x, -2 / 3) / 3,
        '2^x': (x) => math.pow(2, x) * math.ln2,
        'e^(x^2)': (x) => 2 * x * math.exp(x * x),
        'sqrt(1+x^2)': (x) => x / math.sqrt(1 + x * x),
        'atan(x)': (x) => 1 / (1 + x * x),
        'tanh(x)': (x) => 4 / math.pow(math.exp(x) + math.exp(-x), 2),
        'log(2, x)': (x) => 1 / (x * math.ln2),
        '|x-3|': (x) => (x - 3).sign,
        '{x < 1: x^2; 2x}': (x) => x < 1 ? 2 * x : 2,
        'sin^2(x)': (x) => math.sin(2 * x),
        'integral(t^2, t, 0, x)': (x) => x * x,
        'sum(x^k, k, 0, 3)': (x) => 1 + 2 * x + 3 * x * x,
      };
      for (final MapEntry(key: formula, value: expected) in cases.entries) {
        for (final x in [0.3, 0.9, 2.0]) {
          expect(
            at(x, 'deriv($formula, x)'),
            closeTo(expected(x), expected(x).abs() * 1e-10 + 1e-12),
            reason: "$formula' at $x",
          );
        }
      }
      expect(at(0, 'deriv(x^2, x)'), 0);
      expect(at(-8, 'deriv(x^(1/3), x)'), closeTo(1 / 12, 1e-12));
      expect(at(2, 'deriv(deriv(x^4, x), x)'), closeTo(48, 1e-10));
    });

    test('what has no exact derivative is measured', () {
      expect(at(2.5, 'deriv(gamma(x), x)'), closeTo(0.9347, 1e-3));
      expect(at(2.5, 'deriv(atan2(x, 1), x)'), closeTo(1 / 7.25, 1e-8));
    });

    test('integrals', () {
      check({
        'integral(x^2, x, 0, 1)': 1 / 3,
        'integral(sin(x), x, 0, pi)': 2,
        'integral(1/t, t, 1, e)': 1,
        'integral(t, t, 1, 0)': -0.5,
        'integral(5, t, 0, 2)': 10,
        'integral(integral(s*t, s, 0, t), t, 0, 2)': 2,
      });
      expect(
        at(30, 'integral(sin(t), t, 0, x)'),
        closeTo(1 - math.cos(30), 1e-9),
      );
      expect(at(2, 'integral(x*t, t, 0, x)'), closeTo(4, 1e-12));
      expect(at(1, 'integral(a*t, t, 0, x)', {'a': 4}), closeTo(2, 1e-12));
    });

    test('sums and products', () {
      check({
        'sum(k, k, 1, 100)': 5050,
        'sum(k^2, k, 1, x)': 14,
        'product(k, k, 1, 5)': 120,
        'sum(k, k, 3, 2)': 0,
        'product(k, k, 3, 2)': 1,
        'sum(sum(j*k, j, 1, k), k, 1, 2)': 7,
        'sum(k, k, 0, 1e9)': double.nan,
      }, x: 3);
      expect(at(1, 'sum(x^k/k!, k, 0, 20)'), closeTo(math.e, 1e-14));
    });

    test('a bound variable does not leak', () {
      expect(at(5, 'k + sum(k, k, 1, 3)', {'k': 100}), 106);
      expect(at(5, 'x + integral(x, x, 0, 2)'), 7);
    });
  });

  group('variables', () {
    test('x, t and theta all name the variable of the curve', () {
      expect(
        [at(2, 'x'), at(2, 't'), at(2, 'theta'), at(2, 'θ')],
        [2, 2, 2, 2],
      );
      expect(at(2, 'Theta'), 2);
      expect(at(2, 't1'), isNaN);
      expect(at(2, 'tan(x)'), math.tan(2));
    });

    test('t and theta can be parameters', () {
      expect(at(2, 'x + t', {'t': 5}), 7);
      expect(at(2, 'sin(theta + t)', {'t': 5}), math.sin(7));
      expect(at(2, 't', {'t': 5}), 5);
    });

    test('two names for one variable have no value', () {
      expect(at(2, 'x + t'), isNaN);
      expect(at(2, 'x + theta', {'t': 1}), isNaN);
      expect(parser.evaluateMany('x + t', [1, 2]), everyElement(isNaN));
    });

    test('parameters are bound by name', () {
      expect(at(2, 'a*x + b_1', {'a': 3, 'b_1': 1, 'unused': 9}), 7);
      expect(at(2, 'a*x'), isNaN);
      expect(at(2, 'a*x', {'a': 1}), 2);
      expect(at(2, 'a*x'), isNaN, reason: 'the last value is gone');
      expect(at(2, 'x', {'x': 100}), 2, reason: 'x runs along the curve');
      expect(at(2, 'gamma*x', {'gamma': 4}), 8);
      expect(at(2, 'A*a', {'a': 2, 'A': 5}), 10);
      expect(at(1, 't + t_a', {'t_a': 10}), 11);
      expect(at(0, 'x_1 * 2', {'x_1': 5}), 10);
    });

    test('many values are the same as one by one', () {
      final xs = [for (var i = -20; i <= 20; i++) i / 7];
      for (final formula in [
        'sin(x)/x',
        '{x < 0: -x; a*x}',
        'sum(x^k/k!, k, 0, 5)',
        'deriv(x^3, x)',
        'nope(',
      ]) {
        final many = parser.evaluateMany(formula, xs, {'a': 2});
        for (final (i, x) in xs.indexed) {
          final one = at(x, formula, {'a': 2});
          expect(many[i], one.isNaN ? isNaN : one, reason: '$formula at $x');
        }
      }
    });
  });

  group('functions of the host', () {
    test('take parameters and each other', () {
      final own = MathParser()
        ..defineFunction('f', body: 'a*x^2')
        ..defineFunction('g', body: 'f(x-1) + exp(x)')
        ..defineFunction(
          'mix',
          body: '(1-s)*u + s*v',
          parameters: ['u', 'v', 's'],
        );
      expect(own.evaluate('f(3)', 0, {'a': 2}), 18);
      expect(own.evaluate('f(x)+f(2x)', 1, {'a': 1}), 5);
      expect(own.evaluate('g(1)', 0, {'a': 2}), closeTo(math.e, 1e-15));
      expect(own.evaluate('f(f(x))', 2, {'a': 1}), 16);
      expect(own.evaluate('mix(x, 10, 0.5)', 4), 7);
      expect(own.evaluate('deriv(f(x), x)', 3, {'a': 1}), closeTo(6, 1e-12));
      expect((own.inspect('f(x)') as ValidExpression).variables, {'x', 'a'});
    });

    test('work from the moment they are defined', () {
      final own = MathParser();
      expect(own.evaluate('area(2)', 0), isNaN);
      expect(own.evaluateMany('area(x)', [2, 3]), everyElement(isNaN));
      own.defineFunction('area', body: 'pi*x^2');
      expect(own.evaluate('area(2)', 0), closeTo(4 * math.pi, 1e-14));
      expect(own.evaluateMany('area(x)', [1]), [closeTo(math.pi, 1e-14)]);
      own.clearFunctions();
      expect(own.evaluate('area(2)', 0), isNaN);
    });

    test('can be replaced and removed', () {
      final own = MathParser()..defineFunction('f', body: 'x+1');
      final before = own.cacheGeneration;
      expect(own.evaluate('f(1)', 0), 2);
      own.defineFunction('f', body: 'x+2');
      expect(own.evaluate('f(1)', 0), 3);
      expect(own.cacheGeneration, greaterThan(before));
      own
        ..clearFunctions()
        ..defineFunction('sin', body: '42*x');
      expect(own.evaluate('sin(1)', 0), 42);
    });

    test('cannot run in circles', () {
      final own = MathParser()
        ..defineFunction('f', body: 'g(x)')
        ..defineFunction('g', body: 'f(x)');
      expect(own.evaluate('f(1)', 0), isNaN);
      expect(
        '${own.inspect('f(1)')}',
        'In "f": In "g": "f" is defined by itself',
      );
    });

    test('need a simple name', () {
      expect(
        () => MathParser().defineFunction('f(x)', body: 'x'),
        throwsArgumentError,
      );
      expect(
        () => MathParser().defineFunction('f', body: 'x', parameters: []),
        throwsArgumentError,
      );
    });
  });

  group('inspect', () {
    test('writes the same formula in the same way', () {
      expect(normal('2x²'), normal('2 * x ^ 2'));
      expect(normal('2x²'), '2 * (x ^ 2)');
      expect(normal('x > 1 or x < 0'), '(x > 1) or (x < 0)');
      expect(normal('-x + sin 2x'), '(-x) + sin(2 * x)');
      expect(normal('{x<0: 1, 2}'), '{x < 0: 1; 2}');
      expect(normal('integral(t^2, t, 0, x)'), 'integral(t ^ 2, t, 0, x)');
    });

    test('finds the variables', () {
      Set<String> names(String f) =>
          (parser.inspect(f) as ValidExpression).variables;
      expect(names('a*sin(t) + b_1*e^pi'), {'a', 't', 'b_1'});
      expect(names('sum(k*x, k, 1, n)'), {'x', 'n'});
      expect(names('5'), isEmpty);
    });

    test('says what is wrong and where', () {
      final cases = {
        '': 'The formula is empty @0',
        '   ': 'The formula is empty @3',
        'sin(x': '")" is missing after the arguments of "sin" @5',
        '(x+1': '")" is missing after the formula in parentheses @4',
        'x+1)': '")" does not belong here @3',
        'x + * 2': 'A value is missing before "*" @4',
        'x +': 'The formula ends too early @3',
        '2 3': 'An operator is missing before "3" @2',
        'foo(x)': 'There is no function "foo" @0',
        '1 + bar(x)': 'There is no function "bar" @4',
        'atan2(x)': '"atan2" takes 2 arguments, not 1 @0',
        'sin(x, 2)': '"sin" takes 1 argument, not 2 @0',
        'sin': '"sin" needs an argument @0',
        r'x $ 2': r'"$" has no meaning in a formula @2',
        'y = x': 'An equation has no value. Write "==" to compare @2',
        'deriv(x)':
            '"deriv" takes a formula and a variable, like deriv(x^2, x) @0',
        'integral(x, x, 0)':
            '"integral" takes a formula, a variable and two bounds, '
            'like integral(k^2, k, 0, 4) @0',
        '|x': '"|" is missing after the absolute value @2',
      };
      for (final MapEntry(key: formula, value: message) in cases.entries) {
        expect(normal(formula), message, reason: formula);
        expect(value(formula), isNaN);
      }
    });

    test('refuses what could stall the app', () {
      expect(normal('x+' * 40000), contains('longer than'));
      expect(
        normal('${'(' * 1500}x${')' * 1500}'),
        contains('nested too deep'),
      );
      expect(normal('${'-' * 3000}x'), contains('nested too deep'));
      expect(normal('x${'^x' * 1500}'), contains('nested too deep'));
      expect(normal('x${'+x' * 1500}'), isNot(contains('nested')));
    });
  });

  test('formulas are read once', () {
    final own = MathParser(maxCachedExpressions: 2);
    for (var i = 0; i < 5; i++) {
      own
        ..evaluate('x+1', 0)
        ..evaluate('bad(', 0)
        ..evaluateMany('x+1', [1, 2])
        ..inspect('x+1');
    }
    expect(own.parseCount, 2);
    own
      ..evaluate('x+1', 0)
      ..evaluate('x+3', 0)
      ..evaluate('x+1', 0);
    expect(own.parseCount, 3, reason: 'the older of the two made room');
    expect(() => MathParser(maxCachedExpressions: 0), throwsArgumentError);
  });

  group('equations and inequalities', () {
    test('split into one side and a relation', () {
      final r = parser.resolveImplicit('x^2 + y^2 = 4');
      expect(r.operator, ImplicitOperator.equals);
      expect(r.rewrittenExpression, '(x^2 + y^2) - (4)');
      expect(r.operatorExplicit, isTrue);
      expect(
        parser.resolveImplicit('y ≥ x').operator,
        ImplicitOperator.greaterEqual,
      );
      expect(parser.resolveImplicit('x*y').operatorExplicit, isFalse);
      expect(parser.resolveImplicit('x != y').operatorExplicit, isFalse);
      expect(parser.resolveImplicit('x < 1 > y').operatorExplicit, isFalse);
    });

    test('a relation inside of cases stays there', () {
      final r = parser.resolveImplicit('y = {x < 0: 1; x}');
      expect(r.operator, ImplicitOperator.equals);
      expect(r.rewrittenExpression, '(y) - ({x < 0: 1; x})');
    });

    test('a chain is a band', () {
      final r = parser.resolveImplicit('1 < x^2 + y^2 <= 4');
      expect(r.operator, ImplicitOperator.lessEqual);
      double at(double x, double y) =>
          parser.evaluate(r.rewrittenExpression, x, {'y': y});
      expect(at(0, 0), greaterThan(0));
      expect(at(1.5, 0), lessThan(0));
      expect(at(3, 0), greaterThan(0));
      final falling = parser.resolveImplicit('4 > x > 1');
      expect(falling.operator, ImplicitOperator.greater);
      expect(parser.evaluate(falling.rewrittenExpression, 2), greaterThan(0));
      expect(parser.evaluate(falling.rewrittenExpression, 5), lessThan(0));
    });
  });

  test('lists its functions', () {
    expect(
      MathParser.functionNames,
      containsAll(['sin', 'deriv', 'nCr', 'if']),
    );
    expect(MathParser.functionNames, isNot(contains('arcsin')));
  });

  test('a formula with too many operators is refused, and quickly', () {
    final parser = MathParser();
    final watch = Stopwatch()..start();
    for (final source in [
      List.filled(30000, 'x').join('+'),
      List.filled(30000, 'x').join(' '),
      'sin ${List.filled(30000, 'x').join(' ')}',
      'x${'!' * 30000}',
    ]) {
      expect(parser.inspect(source), isA<InvalidExpression>());
      expect(parser.evaluate(source, 1), isNaN);
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    expect(parser.evaluate(List.filled(2000, 'x').join('+'), 1), 2000);
  });
}
