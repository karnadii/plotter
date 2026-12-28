// Torture tests for the public numerical facade.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  final random = math.Random(20261130);

  double coord() => switch (random.nextInt(7)) {
    0 => double.nan,
    1 => double.infinity,
    2 => double.negativeInfinity,
    3 => -0.0,
    4 => random.nextDouble() * 100 - 50,
    5 => 1e300,
    _ => double.minPositive,
  };

  test('PlotMath solvers stay total on adversarial inputs', () {
    for (var i = 0; i < 400; i++) {
      final a = coord();
      final b = coord();
      double f(double x) => x * x - 2;
      expect(
        () => PlotMath.brentRoot(f, a, b),
        returnsNormally,
        reason: 'brent $i',
      );
      expect(
        () => PlotMath.goldenSectionExtremum(f, a, b),
        returnsNormally,
        reason: 'golden $i',
      );
      expect(
        () =>
            PlotMath.parabolicVertex(a, coord(), b, coord(), coord(), coord()),
        returnsNormally,
        reason: 'vertex $i',
      );
    }
  });

  test('PlotMath.geometry helpers stay total', () {
    for (var i = 0; i < 400; i++) {
      expect(
        () => PlotMath.chordDeviation(
          coord(),
          coord(),
          coord(),
          coord(),
          coord(),
          coord(),
        ),
        returnsNormally,
        reason: 'chord $i',
      );
      expect(
        () => PlotMath.segmentNeedsRefinement(
          ax: coord(),
          ay: coord(),
          bx: coord(),
          by: coord(),
          mx: coord(),
          my: coord(),
          width: coord(),
          height: coord(),
        ),
        returnsNormally,
        reason: 'segment $i',
      );
    }
  });
}
