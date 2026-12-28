import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Large, deterministic test suite for the shared Riemann sampling kernel.
///
/// Covers rectangle geometry for all four rules, exact sums for linear
/// functions, the trapezoidal = (left + right) / 2 identity, convergence for
/// x^2 and sin, and adversarial (non-finite / throwing / invalid) inputs.
void main() {
  const allMethods = RiemannMethod.values;

  void expectClose(
    double actual,
    double expected, {
    double tolerance = 1e-9,
    String? reason,
  }) {
    expect(
      (actual - expected).abs(),
      lessThanOrEqualTo(tolerance),
      reason: reason ?? '$actual != $expected (tol=$tolerance)',
    );
  }

  const linearCases = <({double m, double c, double a, double b})>[
    (m: 1, c: 0, a: 0, b: 1),
    (m: 2, c: 3, a: 1, b: 3),
    (m: -1, c: 5, a: 0, b: 2),
    (m: 0.5, c: -2, a: -3, b: 4),
    (m: 3, c: 0, a: -2, b: 2),
    (m: -2.5, c: 1.25, a: -1, b: 1),
    (m: 7, c: -4, a: 0.25, b: 2.75),
    (m: 1, c: 1, a: -5, b: 5),
  ];

  double linearValue(double m, double c, double x) => m * x + c;
  double linearIntegral(double m, double c, double a, double b) =>
      m * (b * b - a * a) / 2 + c * (b - a);

  group('rectangle geometry on f(x)=x over [0,1]', () {
    for (final method in allMethods) {
      for (final n in [1, 2, 3, 5, 8, 13]) {
        test('${method.name}: n=$n produces exact partition geometry', () {
          final rectangles = PlotMath.riemannRectangles(
            (x) => x,
            0,
            1,
            n,
            method,
          );
          expect(rectangles.length, n);
          final width = 1 / n;
          for (var i = 0; i < n; i++) {
            final r = rectangles[i];
            expectClose(r.left, i * width);
            expectClose(r.right, i == n - 1 ? 1.0 : (i + 1) * width);
            expectClose(r.right - r.left, width);
            expect(r.method, method);
            final expectedSampleX = switch (method) {
              RiemannMethod.left => r.left,
              RiemannMethod.right => r.right,
              RiemannMethod.midpoint => (r.left + r.right) / 2,
              RiemannMethod.trapezoidal => (r.left + r.right) / 2,
            };
            expectClose(r.sampleX, expectedSampleX);
            expectClose(r.sampleY, r.sampleX);
            final expectedHeight = method == RiemannMethod.trapezoidal
                ? (r.left + r.right) / 2
                : r.sampleX;
            expectClose(r.height, expectedHeight);
          }
        });
      }
    }
  });

  group('rectangle geometry on f(x)=x^2 over [-1,2]', () {
    for (final method in allMethods) {
      for (final n in [1, 2, 4]) {
        test('${method.name}: n=$n height/sampleY follow the rule', () {
          final rectangles = PlotMath.riemannRectangles(
            (x) => x * x,
            -1,
            2,
            n,
            method,
          );
          expect(rectangles.length, n);
          final width = 3 / n;
          for (var i = 0; i < n; i++) {
            final r = rectangles[i];
            expectClose(r.left, -1 + i * width);
            expectClose(r.right, i == n - 1 ? 2.0 : -1 + (i + 1) * width);
            final expectedSampleX = switch (method) {
              RiemannMethod.left => r.left,
              RiemannMethod.right => r.right,
              RiemannMethod.midpoint => (r.left + r.right) / 2,
              RiemannMethod.trapezoidal => (r.left + r.right) / 2,
            };
            expectClose(r.sampleX, expectedSampleX);
            expectClose(r.sampleY, r.sampleX * r.sampleX);
            final expectedHeight = method == RiemannMethod.trapezoidal
                ? (r.left * r.left + r.right * r.right) / 2
                : r.sampleX * r.sampleX;
            expectClose(r.height, expectedHeight);
          }
        });
      }
    }
  });

  group('linear functions: every rule matches its analytic formula', () {
    for (final lc in linearCases) {
      for (final n in [1, 2, 5, 10]) {
        final exact = linearIntegral(lc.m, lc.c, lc.a, lc.b);
        final h = (lc.b - lc.a) / n;
        for (final method in allMethods) {
          test('f=${lc.m}x+${lc.c} on [${lc.a},${lc.b}] n=$n '
              '${method.name}', () {
            final sum = PlotMath.riemannSum(
              (x) => linearValue(lc.m, lc.c, x),
              lc.a,
              lc.b,
              n,
              method,
            );
            final expected = switch (method) {
              RiemannMethod.left => exact - lc.m * (lc.b - lc.a) * h / 2,
              RiemannMethod.right => exact + lc.m * (lc.b - lc.a) * h / 2,
              RiemannMethod.midpoint => exact,
              RiemannMethod.trapezoidal => exact,
            };
            expectClose(sum, expected);
          });
        }
      }
    }
  });

  group('trapezoidal equals (left + right) / 2', () {
    for (final n in List<int>.generate(30, (i) => i + 1)) {
      test('x^2 on [0,1] n=$n', () {
        double f(double x) => x * x;
        final left = PlotMath.riemannSum(f, 0, 1, n, RiemannMethod.left);
        final right = PlotMath.riemannSum(f, 0, 1, n, RiemannMethod.right);
        final trap = PlotMath.riemannSum(f, 0, 1, n, RiemannMethod.trapezoidal);
        expectClose(trap, (left + right) / 2);
      });
    }
    for (final n in List<int>.generate(30, (i) => i + 1)) {
      test('sin on [0,pi] n=$n', () {
        final left = PlotMath.riemannSum(
          math.sin,
          0,
          math.pi,
          n,
          RiemannMethod.left,
        );
        final right = PlotMath.riemannSum(
          math.sin,
          0,
          math.pi,
          n,
          RiemannMethod.right,
        );
        final trap = PlotMath.riemannSum(
          math.sin,
          0,
          math.pi,
          n,
          RiemannMethod.trapezoidal,
        );
        expectClose(trap, (left + right) / 2);
      });
    }
  });

  group('convergence of x^2 on [0,1]', () {
    for (final n in [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024]) {
      test('n=$n brackets the exact integral 1/3', () {
        double f(double x) => x * x;
        final left = PlotMath.riemannSum(f, 0, 1, n, RiemannMethod.left);
        final right = PlotMath.riemannSum(f, 0, 1, n, RiemannMethod.right);
        final mid = PlotMath.riemannSum(f, 0, 1, n, RiemannMethod.midpoint);
        final trap = PlotMath.riemannSum(f, 0, 1, n, RiemannMethod.trapezoidal);
        expect(left, lessThan(1 / 3));
        expect(right, greaterThan(1 / 3));
        expect(mid, greaterThanOrEqualTo(left));
        expect(mid, lessThanOrEqualTo(right));
        expect(trap, greaterThanOrEqualTo(left));
        expect(trap, lessThanOrEqualTo(right));
      });
    }
  });

  group('sin on [0,pi] converges to 2', () {
    for (final entry in <({int n, double tolerance})>[
      (n: 1000, tolerance: 1e-5),
      (n: 10000, tolerance: 1e-7),
      (n: 100000, tolerance: 1e-9),
    ]) {
      test('trapezoidal n=${entry.n} within ${entry.tolerance}', () {
        expectClose(
          PlotMath.riemannSum(
            math.sin,
            0,
            math.pi,
            entry.n,
            RiemannMethod.trapezoidal,
          ),
          2,
          tolerance: entry.tolerance,
        );
      });
    }
  });

  group('invalid requests fail soft', () {
    const invalid = <({double a, double b, int count})>[
      (a: 1, b: 0, count: 5),
      (a: 0, b: 0, count: 5),
      (a: 2, b: 2, count: 1),
      (a: 0, b: 1, count: 0),
      (a: 0, b: 1, count: -3),
      (a: double.nan, b: 1, count: 5),
      (a: 0, b: double.nan, count: 5),
      (a: double.infinity, b: 1, count: 5),
      (a: 0, b: double.infinity, count: 5),
      (a: double.negativeInfinity, b: 1, count: 5),
      (a: 0, b: double.negativeInfinity, count: 5),
    ];
    for (final entry in invalid) {
      test('a=${entry.a} b=${entry.b} n=${entry.count}', () {
        final rectangles = PlotMath.riemannRectangles(
          (x) => x,
          entry.a,
          entry.b,
          entry.count,
          RiemannMethod.midpoint,
        );
        expect(rectangles, isEmpty);
        expect(
          PlotMath.riemannSum(
            (x) => x,
            entry.a,
            entry.b,
            entry.count,
            RiemannMethod.midpoint,
          ).isNaN,
          isTrue,
        );
      });
    }
  });

  group('non-finite and throwing function values', () {
    for (final method in allMethods) {
      for (final bad in <double>[
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        test('${method.name}: constant $bad height is zero', () {
          final rectangles = PlotMath.riemannRectangles(
            (x) => bad,
            0,
            1,
            3,
            method,
          );
          expect(rectangles.length, 3);
          for (final r in rectangles) {
            expect(r.height, 0);
            expect(r.sampleY, 0);
          }
          expect(PlotMath.riemannSum((x) => bad, 0, 1, 3, method), 0);
        });
      }
    }

    for (final method in allMethods) {
      test('${method.name}: throwing evaluator becomes zero', () {
        double throwing(double x) => throw const FormatException('bad');
        final rectangles = PlotMath.riemannRectangles(
          throwing,
          0,
          1,
          4,
          method,
        );
        expect(rectangles.length, 4);
        for (final r in rectangles) {
          expect(r.height, 0);
        }
        expect(PlotMath.riemannSum(throwing, 0, 1, 4, method), 0);
      });
    }

    for (final method in allMethods) {
      for (final badAtLeft in [true, false]) {
        test('${method.name}: one non-finite endpoint (left=$badAtLeft)', () {
          double f(double x) {
            if (badAtLeft ? x == 0 : x == 1) return double.nan;
            return x + 1;
          }

          final rectangles = PlotMath.riemannRectangles(f, 0, 1, 1, method);
          expect(rectangles, hasLength(1));
          expect(rectangles.single.height.isFinite, isTrue);
          if (method == RiemannMethod.trapezoidal) {
            expect(rectangles.single.height, 0);
          }
          expect(rectangles.single.sampleY.isFinite, isTrue);
        });
      }
    }
  });

  group('constant functions and symmetry', () {
    for (final method in allMethods) {
      for (final c in [0.0, 2.5, -7.0]) {
        test('${method.name}: f=$c over [-2,3] sums to ${c * 5}', () {
          expectClose(PlotMath.riemannSum((x) => c, -2, 3, 9, method), c * 5);
        });
      }
    }

    for (final n in [1, 2, 3, 5, 10, 20, 50, 100]) {
      test('odd function over [-1,1]: trapezoidal n=$n is zero', () {
        expectClose(
          PlotMath.riemannSum((x) => x, -1, 1, n, RiemannMethod.trapezoidal),
          0,
        );
      });
    }
  });

  group('single-partition sanity', () {
    for (final method in allMethods) {
      for (final entry in <({double a, double b})>[
        (a: 0, b: 1),
        (a: -3, b: -1),
        (a: 2, b: 5),
      ]) {
        test('${method.name}: [${entry.a},${entry.b}] one rectangle', () {
          final rectangles = PlotMath.riemannRectangles(
            (x) => x,
            entry.a,
            entry.b,
            1,
            method,
          );
          expect(rectangles, hasLength(1));
          final r = rectangles.single;
          expect(r.left, entry.a);
          expect(r.right, entry.b);
          expectClose(
            (r.right - r.left) * r.height,
            PlotMath.riemannSum((x) => x, entry.a, entry.b, 1, method),
          );
        });
      }
    }
  });

  group('large partitions stay accurate', () {
    test('trapezoidal x^2 n=100000 matches 1/3', () {
      expectClose(
        PlotMath.riemannSum(
          (x) => x * x,
          0,
          1,
          100000,
          RiemannMethod.trapezoidal,
        ),
        1 / 3,
      );
    });
    test('midpoint x^2 n=100000 matches 1/3', () {
      expectClose(
        PlotMath.riemannSum((x) => x * x, 0, 1, 100000, RiemannMethod.midpoint),
        1 / 3,
      );
    });
    test('trapezoidal linear n=100000 stays exact', () {
      expectClose(
        PlotMath.riemannSum(
          (x) => 3 * x + 2,
          0,
          1,
          100000,
          RiemannMethod.trapezoidal,
        ),
        3.5,
      );
    });
  });
}
