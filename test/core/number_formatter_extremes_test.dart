import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/plot_number_formatter.dart';

/// Regression: when a cursor world-coord lands in the sub-normal range
/// (e.g. `1e-323` from a log-axis plot whose `xMin` clamped to `-230`),
/// `PlotNumberFormatter.format` used to crash in `_formatScientific` because
/// the decade power was computed with an int base (`math.pow(10, exp)`
/// overflows int64 for large exponents), producing a non-finite
/// mantissa. The formatter now uses a double base and falls back to
/// the engine-style exponent string when the intermediate is still
/// non-finite.
void main() {
  group('PlotNumberFormatter scientific edge cases', () {
    test('does not throw on sub-normal mantissas', () {
      for (final v in [1e-310, 1e-323, 5e-324, -1e-323]) {
        expect(
          () => PlotNumberFormatter.format(v),
          returnsNormally,
          reason: 'value=$v must not crash',
        );
      }
    });

    test('sub-normal values render as scientific notation', () {
      // 5e-324 underflows the decade power to zero, so the formatter
      // falls back to the engine-style exponent string — still
      // scientific notation, exact and crash-free.
      expect(PlotNumberFormatter.format(5e-324), '5e-324');
    });
  });

  group('PlotNumberFormatter.formatLogDecade', () {
    test('positive exponent uses superscript digits', () {
      expect(PlotNumberFormatter.formatLogDecade(0), '10⁰');
      expect(PlotNumberFormatter.formatLogDecade(2), '10²');
      expect(PlotNumberFormatter.formatLogDecade(8), '10⁸');
    });

    test('negative exponent uses superscript minus', () {
      expect(PlotNumberFormatter.formatLogDecade(-1), '10⁻¹');
      expect(PlotNumberFormatter.formatLogDecade(-3), '10⁻³');
    });
  });
}
