// Direct tests for calculator-grade POI refinement kernels.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/math/scalar_solvers.dart';

void main() {
  group('Brent root refinement', () {
    test('refines sqrt(2) to 1e-12', () {
      final root = brentRoot((x) => x * x - 2, 1, 2);
      expect(root, closeTo(math.sqrt(2), 1e-12));
    });

    test('refines sin(x) root to pi', () {
      final root = brentRoot(math.sin, 3, 4);
      expect(root, closeTo(math.pi, 1e-12));
    });

    test('exact endpoint root returns immediately', () {
      expect(brentRoot((x) => x, 0, 1), 0);
      expect(brentRoot((x) => x, -1, 0), 0);
    });

    test('degenerate bracket returns midpoint fail-soft', () {
      expect(brentRoot((x) => x * x + 1, 0, 2), 1);
      expect(brentRoot((x) => double.nan, 0, 2), 1);
    });
  });

  group('Golden-section extrema', () {
    test('finds a minimum to 1e-10', () {
      final (:x, :y) = goldenSectionExtremum(
        (x) => (x - 0.3) * (x - 0.3),
        0,
        1,
      );
      expect(x, closeTo(0.3, 1e-9));
      expect(y, closeTo(0, 1e-9));
    });

    test('finds a maximum with maximize: true', () {
      final (:x, :y) = goldenSectionExtremum(
        (x) => -(x - 0.7) * (x - 0.7),
        0,
        1,
        maximize: true,
      );
      expect(x, closeTo(0.7, 1e-9));
      expect(y, closeTo(0, 1e-9));
    });

    test('degenerate interval is fail-soft', () {
      final (:x, :y) = goldenSectionExtremum((x) => x, 2, 2);
      expect(x, 2);
      expect(y, 2);
    });
  });
}
