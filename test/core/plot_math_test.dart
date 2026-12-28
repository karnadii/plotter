// Public PlotMath facade and annotation guard helpers.

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/math/scalar_solvers.dart' as poi;
import 'package:plotter/src/core/math/sample_math.dart' as sample_math;

void main() {
  group('PlotMath', () {
    test('quantizeToStep snaps to the nearest multiple', () {
      expect(PlotMath.quantizeToStep(2.1, 1), 2);
      expect(PlotMath.quantizeToStep(2.7, 1), 3);
      expect(PlotMath.quantizeToStep(-2.4, 0.5), -2.5);
      expect(PlotMath.quantizeToStep(3, 0), 3);
    });

    test('quantizeToStep is fail-soft on degenerate and huge inputs', () {
      const huge = 1e300;
      expect(PlotMath.quantizeToStep(huge, 1), huge);
      expect(PlotMath.quantizeToStep(1e16, 0.5), 1e16);
      expect(PlotMath.quantizeToStep(double.nan, 1).isNaN, isTrue);
      expect(PlotMath.quantizeToStep(double.infinity, 1).isInfinite, isTrue);
      expect(PlotMath.quantizeToStep(2, double.nan), 2);
      expect(PlotMath.quantizeToStep(2, -1), 2);
      expect(PlotMath.quantizeToStep(2, double.infinity), 2);
      expect(
        () => PlotMath.quantizeToStep(huge, double.minPositive),
        returnsNormally,
      );
    });

    test('brentRoot matches the internal kernel', () {
      double f(double x) => x * x - 2;
      expect(PlotMath.brentRoot(f, 1, 2), poi.brentRoot(f, 1, 2));
      expect(PlotMath.brentRoot(f, 1, 2), closeTo(1.41421356237, 1e-11));
    });

    test('goldenSectionExtremum matches the internal kernel', () {
      double f(double x) => -(x - 0.5) * (x - 0.5);
      final a = PlotMath.goldenSectionExtremum(f, 0, 1, maximize: true);
      final b = poi.goldenSectionExtremum(f, 0, 1, maximize: true);
      expect(a.x, b.x);
      expect(a.x, closeTo(0.5, 1e-9));
    });

    test('geometry helpers delegate bit-for-bit', () {
      expect(
        PlotMath.chordDeviation(0, 0, 10, 0, 5, 3),
        sample_math.chordDeviation(0, 0, 10, 0, 5, 3),
      );
      expect(PlotMath.parabolicVertex(0, 0, 1, 1, 2, 0).x, closeTo(1, 1e-12));
      expect(
        PlotMath.segmentNeedsRefinement(
          ax: 0,
          ay: 0,
          bx: 10,
          by: 0,
          mx: 5,
          my: 3,
          width: 100,
          height: 100,
          threshold: 1,
        ),
        isTrue,
      );
    });
  });

  group('AnnotationPaintGuards', () {
    test('culls non-finite and non-positive log coordinates', () {
      const linear = ScaleSpec();
      const logLog = ScaleSpec.logLog;
      expect(AnnotationPaintGuards.isPlottable(1, 2, linear), isTrue);
      expect(AnnotationPaintGuards.isPlottable(double.nan, 2, linear), isFalse);
      expect(AnnotationPaintGuards.isPlottable(-1, 2, logLog), isFalse);
      expect(AnnotationPaintGuards.isPlottable(1, -2, logLog), isFalse);
    });

    test('claimRect suppresses overlaps', () {
      final placed = <ui.Rect>[];
      final first = ui.Rect.fromLTWH(0, 0, 10, 10);
      expect(AnnotationPaintGuards.claimRect(placed, first, 2), first);
      expect(
        AnnotationPaintGuards.claimRect(
          placed,
          ui.Rect.fromLTWH(11, 0, 5, 5),
          2,
        ),
        isNull,
      );
      expect(placed, hasLength(1));
    });
  });
}
