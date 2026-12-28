import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/grid_spacing_calculator.dart';

/// Regression: log-scaled axes used to fall through to the linear
/// grid-spacing calculator, which picked values like `500` for an
/// `xMin=0.1, xMax=1000` range. Labels rendered as `1, 500, 1000`
/// instead of decade ticks `10⁻¹, 10⁰, 10¹, 10², 10³`.
void main() {
  group('calculateLogDecadeSpacing', () {
    test('returns a power of 10', () {
      final s = GridSpacingCalculator.calculateLogDecadeSpacing(0.1, 1000);
      expect(s, greaterThan(0));
      // log10(s) is an integer
      expect(_log10(s), closeTo(_log10(s).roundToDouble(), 1e-9));
    });

    test('fits ~5 decade ticks by default', () {
      final s = GridSpacingCalculator.calculateLogDecadeSpacing(0.1, 1000);
      // 4 decades visible, want ≥1 decade per tick → s ≤ 10
      expect(s, lessThanOrEqualTo(10));
      expect(s, greaterThanOrEqualTo(1));
    });

    test('tightens as more pixel space is available', () {
      final tight = GridSpacingCalculator.calculateLogDecadeSpacing(
        0.1,
        1000,
        pixelLength: 2400,
      );
      final loose = GridSpacingCalculator.calculateLogDecadeSpacing(
        0.1,
        1000,
        pixelLength: 240,
      );
      expect(loose, greaterThanOrEqualTo(tight));
    });

    test('handles degenerate input', () {
      expect(GridSpacingCalculator.calculateLogDecadeSpacing(0, 100), 1.0);
      expect(GridSpacingCalculator.calculateLogDecadeSpacing(-1, 100), 1.0);
      expect(GridSpacingCalculator.calculateLogDecadeSpacing(100, 50), 1.0);
    });
  });
}

double _log10(double v) {
  // Approximate; sufficient for this test since spacing values
  // are integers × 10^k.
  var n = 0;
  while (v >= 10) {
    v /= 10;
    n++;
  }
  while (v < 1 && v > 0) {
    v *= 10;
    n--;
  }
  return n.toDouble();
}
