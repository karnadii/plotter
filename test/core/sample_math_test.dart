import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/math/sample_math.dart' as sample_math;

/// The shared sampling kernels implement exactly the
/// policy the three inlined copies used before the dedup.
void main() {
  group('chordDeviation', () {
    test('point on segment has zero deviation', () {
      expect(sample_math.chordDeviation(0, 0, 10, 0, 4, 0), closeTo(0, 1e-12));
    });

    test('perpendicular distance to a horizontal chord', () {
      expect(sample_math.chordDeviation(0, 0, 10, 0, 5, 3), closeTo(3, 1e-12));
    });

    test('degenerate segment falls back to endpoint distance', () {
      expect(sample_math.chordDeviation(2, 2, 2, 2, 5, 6), closeTo(5, 1e-12));
    });

    test('projection clamps to segment endpoints', () {
      // (20, 0) projects past b=(10, 0): distance is to the endpoint.
      expect(
        sample_math.chordDeviation(0, 0, 10, 0, 20, 0),
        closeTo(10, 1e-12),
      );
    });
  });

  group('hasSlopeMismatch', () {
    test('spike returning to the chord trips the detector', () {
      // f rockets up and back down inside one base interval: the chord
      // test alone would pass, the slope split must catch it.
      expect(sample_math.hasSlopeMismatch(0, 10, 0, 1), isTrue);
    });

    test('smooth monotone run does not trip', () {
      expect(sample_math.hasSlopeMismatch(0, 1, 2, 1), isFalse);
      expect(sample_math.hasSlopeMismatch(0, 0, 0, 1), isFalse);
    });

    test('degenerate half-interval never trips', () {
      expect(sample_math.hasSlopeMismatch(0, 10, 0, 0), isFalse);
      expect(sample_math.hasSlopeMismatch(0, 10, 0, -1), isFalse);
    });

    test('threshold boundary: relative divergence must exceed 0.5', () {
      // left=1, right=0.6: delta=0.4, mag=1 → 0.4, no trip.
      expect(sample_math.hasSlopeMismatch(0, 1, 1.6, 1), isFalse);
      // left=1, right=0.4: delta=0.6 → trips.
      expect(sample_math.hasSlopeMismatch(0, 1, 1.4, 1), isTrue);
    });
  });

  group('grid ranges', () {
    test('finiteMinMax ignores gaps and reports all-gap as null', () {
      final range = sample_math.finiteMinMax(const [
        double.nan,
        3.0,
        1.0,
        double.infinity,
        2.0,
      ]);
      expect(range.min, 1.0);
      expect(range.max, 3.0);
      final empty = sample_math.finiteMinMax(const [
        double.nan,
        double.infinity,
      ]);
      expect(empty.min, isNull);
      expect(empty.max, isNull);
    });
  });

  group('Dormand-Prince tableau', () {
    test('fifth- and fourth-order weights are consistent (sum to 1)', () {
      // Constant slope 1 over h: a consistent tableau advances exactly h.
      const y0 = 0.0;
      const h = 0.1;
      final y5 = sample_math.dp45Estimate5(y0, h, 1, 1, 1, 1, 1);
      expect(y5, closeTo(0.1, 1e-12));
      final y4 = sample_math.dp45Estimate4(y0, h, 1, 1, 1, 1, 1, 1);
      expect(y4, closeTo(0.1, 1e-12));
    });

    test('identical estimates have zero normalized error', () {
      expect(sample_math.dp45ErrorNorm(0, 0.1, 0.1), closeTo(0, 1e-15));
    });

    test('error norm mixes absolute and relative floors', () {
      // err=0.001 at y≈0: atol=1e-4 dominates (rtol term is 0) → 10.
      expect(sample_math.dp45ErrorNorm(0, 0, 0.001), closeTo(10, 1e-9));
    });

    test('shrink/grow preserve step sign', () {
      final fwdShrink = sample_math.dp45ShrinkStep(0.1, 4);
      final backShrink = sample_math.dp45ShrinkStep(-0.1, 4);
      expect(fwdShrink, greaterThan(0));
      expect(backShrink, lessThan(0));
      expect(fwdShrink, closeTo(-backShrink, 1e-15));
      expect(fwdShrink, lessThan(0.1));

      final fwdGrow = sample_math.dp45GrowStep(0.1, 0.25, 1.0);
      final backGrow = sample_math.dp45GrowStep(-0.1, 0.25, 1.0);
      expect(fwdGrow, greaterThan(0.1));
      expect(backGrow, closeTo(-fwdGrow, 1e-15));
    });
  });

  group('trajectoryBudgetAllows', () {
    test('null cap always allows (sync-lane contract)', () {
      expect(
        sample_math.trajectoryBudgetAllows(maxEvals: null, evals: 1000000),
        isTrue,
      );
    });

    test('capped lane stops at the cap', () {
      expect(
        sample_math.trajectoryBudgetAllows(maxEvals: 10, evals: 9),
        isTrue,
      );
      expect(
        sample_math.trajectoryBudgetAllows(maxEvals: 10, evals: 10),
        isFalse,
      );
    });
  });
}
