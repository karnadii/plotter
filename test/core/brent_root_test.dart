// Calculator-grade precision torture for the shared Brent root-refinement
// kernel. Every case is registered as its own [test] via loops so the suite
// genuinely exercises hundreds of independently-reported brackets.
//
// The kernel promises a `1e-12` tolerance (absolute for small roots, relative
// for large ones); these cases check that promise against analytic roots across
// polynomials, trigonometry, exponentials/logs, rationals, stiff/flat
// scalings, and extreme magnitudes, plus fail-soft adversarial brackets.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/math/scalar_solvers.dart';

class _RootCase {
  final String label;
  final double Function(double x) f;
  final double a;
  final double b;
  final double root;

  const _RootCase(this.label, this.f, this.a, this.b, this.root);
}

/// Absolute tolerance with a relative floor for large-magnitude roots.
double _tolFor(double root) => 1e-12 * (root.abs() > 1.0 ? root.abs() : 1.0);

void _checkRoot(_RootCase c) {
  final got = brentRoot(c.f, c.a, c.b);
  final err = (got - c.root).abs();
  final tol = _tolFor(c.root);
  expect(got.isFinite, isTrue, reason: '${c.label}: non-finite result $got');
  expect(
    err,
    lessThanOrEqualTo(tol),
    reason: '${c.label}: got $got, expected ${c.root}, err $err > $tol',
  );
}

List<_RootCase> _linearCases() {
  final roots = <double>[
    for (var i = -30; i <= 30; i++) i.toDouble(),
    -1e9,
    -1e6,
    -1e3,
    -1e-9,
    -1e-6,
    -1e-3,
    1e-9,
    1e-6,
    1e-3,
    1e3,
    1e6,
    1e9,
    for (var i = -20; i <= 20; i++) i / 7,
  ];
  return [
    for (final r in roots)
      _RootCase(
        'linear x-$r',
        (x) => x - r,
        r - math.max(1.0, r.abs() * 0.01),
        r + math.max(1.0, r.abs() * 0.01),
        r,
      ),
  ];
}

List<_RootCase> _quadraticCases() {
  final cases = <_RootCase>[];
  const anchors = [-9.0, -6.0, -3.0, -1.0, 1.0, 3.0, 6.0, 9.0];
  for (var i = 0; i < anchors.length; i++) {
    for (var j = i + 1; j < anchors.length; j++) {
      final r = anchors[i];
      final s = anchors[j];
      cases.add(
        _RootCase(
          'quad roots $r,$s',
          (x) => (x - r) * (x - s),
          r - 0.25,
          (r + s) * 0.5,
          r,
        ),
      );
    }
  }
  for (var i = -10; i <= 10; i++) {
    final r = i / 3;
    final s = r + 3;
    cases.add(
      _RootCase(
        'quad r=$r s=$s',
        (x) => (x - r) * (x - s),
        r - 0.5,
        r + 1.5,
        r,
      ),
    );
  }
  return cases;
}

List<_RootCase> _monomialCases() {
  final cases = <_RootCase>[];
  for (final n in [2, 3, 4, 5, 6, 7, 8]) {
    for (final c in [0.25, 2.0, 10.0, 100.0, 1e-6, 1e6]) {
      final root = math.pow(c, 1 / n).toDouble();
      cases.add(
        _RootCase(
          'x^$n - $c',
          (x) => math.pow(x, n).toDouble() - c,
          root * 0.5,
          root * 1.5,
          root,
        ),
      );
    }
  }
  return cases;
}

List<_RootCase> _trigCases() {
  final cases = <_RootCase>[];
  for (var k = -10; k <= 10; k++) {
    final root = k * math.pi;
    cases.add(
      _RootCase('sin x root k=$k', math.sin, root - 1.0, root + 1.0, root),
    );
  }
  for (var k = -10; k <= 10; k++) {
    final root = math.pi / 2 + k * math.pi;
    cases.add(
      _RootCase('cos x root k=$k', math.cos, root - 1.0, root + 1.0, root),
    );
  }
  for (var k = -8; k <= 8; k++) {
    final root = k * math.pi;
    cases.add(
      _RootCase('tan x root k=$k', math.tan, root - 0.5, root + 0.5, root),
    );
  }
  return cases;
}

List<_RootCase> _expLogCases() {
  final cases = <_RootCase>[];
  for (final c in [0.1, 0.5, 1.0, 2.0, 5.0, 10.0, 100.0, 1e-3, 1e3]) {
    final root = math.log(c);
    cases.add(
      _RootCase(
        'exp x - $c',
        (x) => math.exp(x) - c,
        root - 2.0,
        root + 2.0,
        root,
      ),
    );
  }
  for (final c in [-4.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 4.0]) {
    final root = math.exp(c);
    cases.add(
      _RootCase(
        'log x - $c',
        (x) => math.log(x) - c,
        root * 0.1,
        root * 10.0,
        root,
      ),
    );
  }
  return cases;
}

List<_RootCase> _rationalCases() {
  return [
    for (final q in [0.01, 0.1, 0.5, 1.0, 2.0, 10.0, 100.0])
      _RootCase(
        '1/x - $q',
        (x) => 1.0 / x - q,
        (1 / q) * 0.5,
        (1 / q) * 1.5,
        1 / q,
      ),
  ];
}

List<_RootCase> _stiffFlatCases() {
  final cases = <_RootCase>[];
  for (final scale in [1e-12, 1e-6, 1.0, 1e6, 1e12]) {
    for (final r in [0.0, 1.0, -1.0, 1e-9, 1e9]) {
      final h = math.max(1.0, r.abs() * 0.01);
      cases.add(
        _RootCase('$scale*(x-$r)', (x) => scale * (x - r), r - h, r + h, r),
      );
    }
  }
  for (final r in [-3.0, -1.0, 0.0, 1.0, 3.0, 1e-9, 1e9]) {
    final h = math.max(1.0, r.abs() * 1e-6);
    cases.add(
      _RootCase(
        '(x-$r)^3',
        (x) => math.pow(x - r, 3).toDouble(),
        r - h,
        r + h,
        r,
      ),
    );
  }
  return cases;
}

void main() {
  group('brentRoot analytic precision', () {
    final allCases = <_RootCase>[
      ..._linearCases(),
      ..._quadraticCases(),
      ..._monomialCases(),
      ..._trigCases(),
      ..._expLogCases(),
      ..._rationalCases(),
      ..._stiffFlatCases(),
    ];

    for (final c in allCases) {
      test(c.label, () => _checkRoot(c));
    }

    group('explicit tolerance overrides', () {
      double Function(double) linear(double r) =>
          (x) => x - r;
      for (final r in [-5.0, 0.0, 0.25, 7.0, 1e9]) {
        test('tight tolerance 1e-14 at $r', () {
          final got = brentRoot(linear(r), r - 1, r + 1, tolerance: 1e-14);
          expect(
            (got - r).abs(),
            lessThanOrEqualTo(1e-12 * (r.abs() > 1 ? r.abs() : 1)),
          );
        });
        test('loose tolerance 1e-6 at $r', () {
          final got = brentRoot(linear(r), r - 1, r + 1, tolerance: 1e-6);
          expect(
            (got - r).abs(),
            lessThanOrEqualTo(1e-6 * (r.abs() > 1 ? r.abs() : 1) + 1e-12),
          );
        });
      }
    });
  });

  group('brentRoot fail-soft adversarial brackets', () {
    test('no sign change, both positive', () {
      final got = brentRoot((x) => x * x + 1, -1, 1);
      expect(got.isFinite, isTrue);
      expect(got, 0.0);
    });

    test('no sign change, both negative', () {
      final got = brentRoot((x) => -(x * x) - 1, -1, 1);
      expect(got.isFinite, isTrue);
      expect(got, 0.0);
    });

    test('endpoint function values are NaN', () {
      final got = brentRoot((x) => double.nan, -1, 1);
      expect(got.isFinite, isTrue);
      expect(got, 0.0);
    });

    test('endpoint function values are Infinity', () {
      final got = brentRoot((x) => double.infinity, -1, 1);
      expect(got.isFinite, isTrue);
      expect(got, 0.0);
    });

    test('mixed non-finite endpoint values', () {
      final got = brentRoot((x) => x.isNegative ? double.nan : 1.0, -1, 1);
      expect(got.isFinite, isTrue);
      expect(got, 0.0);
    });

    test('zero tolerance falls back to midpoint', () {
      final got = brentRoot((x) => x, -2, 4, tolerance: 0.0);
      expect(got.isFinite, isTrue);
      expect(got, 1.0);
    });

    test('negative tolerance falls back to midpoint', () {
      final got = brentRoot((x) => x, -2, 4, tolerance: -1e-3);
      expect(got.isFinite, isTrue);
      expect(got, 1.0);
    });

    test('non-positive maxIterations falls back to midpoint', () {
      final got = brentRoot((x) => x, -2, 4, maxIterations: 0);
      expect(got.isFinite, isTrue);
      expect(got, 1.0);
    });

    test('reversed bracket with sign change stays finite', () {
      final got = brentRoot((x) => x - 2, 5, -1);
      expect(got.isFinite, isTrue);
      expect((got - 2).abs(), lessThanOrEqualTo(1e-12));
    });

    test('reversed bracket without sign change returns midpoint', () {
      final got = brentRoot((x) => x * x + 1, 3, -3);
      expect(got.isFinite, isTrue);
      expect(got, 0.0);
    });

    test('degenerate bracket a == b is finite', () {
      final got = brentRoot((x) => x - 1, 1, 1);
      expect(got.isFinite, isTrue);
    });

    test('bracket root exactly at endpoint a', () {
      final got = brentRoot((x) => x, 0, 2);
      expect(got, 0.0);
    });

    test('bracket root exactly at endpoint b', () {
      final got = brentRoot((x) => x, -2, 0);
      expect(got, 0.0);
    });
  });
}
