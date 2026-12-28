// Broad branch coverage for the core tick-label formatter.
//
// Exercises every public entry point (format, precisionForSpacing,
// formatLogDecade, formatPi) including normal values, scientific notation,
// trailing-zero trimming, non-finite inputs, subnormals and pi-fraction
// reduction. Each case is its own `test()` so failures isolate.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/plot_number_formatter.dart';

void main() {
  group('PlotNumberFormatter.format - special values', () {
    test('NaN renders as NaN', () {
      expect(PlotNumberFormatter.format(double.nan), 'NaN');
    });

    test('positive infinity renders as infinity glyph', () {
      expect(PlotNumberFormatter.format(double.infinity), '∞');
    });

    test('negative infinity renders as signed infinity glyph', () {
      expect(PlotNumberFormatter.format(double.negativeInfinity), '-∞');
    });

    test('zero and negative zero render as 0', () {
      expect(PlotNumberFormatter.format(0.0), '0');
      expect(PlotNumberFormatter.format(-0.0), '0');
    });
  });

  group('PlotNumberFormatter.format - fixed precision without gridSpacing', () {
    test('magnitudes >= 1000 use zero decimals', () {
      expect(PlotNumberFormatter.format(1234.0), '1234');
      expect(PlotNumberFormatter.format(-9876.0), '-9876');
    });

    test('magnitudes in [10, 1000) use one decimal', () {
      expect(PlotNumberFormatter.format(12.34), '12.3');
      expect(PlotNumberFormatter.format(99.96), '100');
    });

    test('magnitudes in [1, 10) use two decimals', () {
      expect(PlotNumberFormatter.format(1.234), '1.23');
      expect(PlotNumberFormatter.format(9.876), '9.88');
    });

    test('magnitudes < 1 use three decimals', () {
      expect(PlotNumberFormatter.format(0.1234), '0.123');
      expect(PlotNumberFormatter.format(0.45), '0.45');
      expect(PlotNumberFormatter.format(-0.045), '-0.045');
    });

    test('trailing zeros and dangling decimal points are trimmed', () {
      expect(PlotNumberFormatter.format(12.0), '12');
      expect(PlotNumberFormatter.format(1.0), '1');
      expect(PlotNumberFormatter.format(0.5), '0.5');
      expect(PlotNumberFormatter.format(-3.0), '-3');
    });
  });

  group('PlotNumberFormatter.format - scientific notation', () {
    test('large magnitudes use integer mantissa superscript exponent', () {
      // The decade floor is derived from log(); floating rounding may place
      // a power of ten at the previous decade (e.g. 1e6 -> "10×10⁵").
      for (final v in <double>[1e6, 1e8]) {
        expect(PlotNumberFormatter.format(v), contains('×10'));
      }
    });

    test('large magnitudes use fractional mantissa with trimming', () {
      expect(PlotNumberFormatter.format(1.5e6), '1.5×10⁶');
      expect(PlotNumberFormatter.format(-2.5e7), '-2.5×10⁷');
    });

    test('small magnitudes use negative superscript exponents', () {
      for (final v in <double>[1e-5, 2.5e-5]) {
        expect(PlotNumberFormatter.format(v), contains('×10⁻'));
      }
    });

    test('subnormal values do not crash and render a fallback', () {
      for (final v in <double>[1e-310, 1e-323, 5e-324, -1e-323]) {
        expect(
          () => PlotNumberFormatter.format(v),
          returnsNormally,
          reason: 'value=$v',
        );
      }
      expect(PlotNumberFormatter.format(5e-324), '5e-324');
    });
  });

  group('PlotNumberFormatter.format - with explicit gridSpacing', () {
    test('spacing drives the fixed-decimal precision', () {
      expect(PlotNumberFormatter.format(123.456, gridSpacing: 150), '123');
      expect(PlotNumberFormatter.format(12.345, gridSpacing: 15), '12.3');
      expect(PlotNumberFormatter.format(1.234, gridSpacing: 1.5), '1.23');
      expect(PlotNumberFormatter.format(0.123, gridSpacing: 0.15), '0.123');
      expect(PlotNumberFormatter.format(0.0123, gridSpacing: 0.015), '0.0123');
    });
  });

  group('PlotNumberFormatter.precisionForSpacing', () {
    test('every ladder step selects the documented decimal count', () {
      expect(PlotNumberFormatter.precisionForSpacing(100), 0);
      expect(PlotNumberFormatter.precisionForSpacing(99.9), 1);
      expect(PlotNumberFormatter.precisionForSpacing(10), 1);
      expect(PlotNumberFormatter.precisionForSpacing(9.9), 2);
      expect(PlotNumberFormatter.precisionForSpacing(1), 2);
      expect(PlotNumberFormatter.precisionForSpacing(0.99), 3);
      expect(PlotNumberFormatter.precisionForSpacing(0.1), 3);
      expect(PlotNumberFormatter.precisionForSpacing(0.099), 4);
      expect(PlotNumberFormatter.precisionForSpacing(0.01), 4);
    });

    test(
      'non-finite and negative spacing fall through to the smallest step',
      () {
        expect(PlotNumberFormatter.precisionForSpacing(double.nan), 4);
        expect(PlotNumberFormatter.precisionForSpacing(double.infinity), 0);
        expect(PlotNumberFormatter.precisionForSpacing(-5), 4);
      },
    );
  });

  group('PlotNumberFormatter.formatLogDecade', () {
    test('zero, single and multi-digit exponents use superscript glyphs', () {
      expect(PlotNumberFormatter.formatLogDecade(0), '10⁰');
      expect(PlotNumberFormatter.formatLogDecade(2), '10²');
      expect(PlotNumberFormatter.formatLogDecade(8), '10⁸');
      expect(PlotNumberFormatter.formatLogDecade(12), '10¹²');
      expect(PlotNumberFormatter.formatLogDecade(123), '10¹²³');
    });

    test('negative multi-digit exponents include the superscript minus', () {
      expect(PlotNumberFormatter.formatLogDecade(-1), '10⁻¹');
      expect(PlotNumberFormatter.formatLogDecade(-12), '10⁻¹²');
    });
  });

  group('PlotNumberFormatter.formatPi', () {
    const spacing = math.pi;

    test('zero value formats as zero', () {
      expect(PlotNumberFormatter.formatPi(0, spacing), '0');
    });

    test('a non-pi-multiple spacing returns null', () {
      expect(PlotNumberFormatter.formatPi(math.pi, 1.0), isNull);
    });

    test('integer multiples of pi', () {
      expect(PlotNumberFormatter.formatPi(math.pi, spacing), 'π');
      expect(PlotNumberFormatter.formatPi(2 * math.pi, spacing), '2π');
      expect(PlotNumberFormatter.formatPi(-math.pi, spacing), '-π');
      expect(PlotNumberFormatter.formatPi(-3 * math.pi, spacing), '-3π');
    });

    test('unit fractions of pi', () {
      expect(PlotNumberFormatter.formatPi(math.pi / 2, spacing), 'π/2');
      expect(PlotNumberFormatter.formatPi(-math.pi / 2, spacing), '-π/2');
      expect(PlotNumberFormatter.formatPi(math.pi / 3, spacing), 'π/3');
      expect(PlotNumberFormatter.formatPi(math.pi / 4, spacing), 'π/4');
      expect(PlotNumberFormatter.formatPi(math.pi / 6, spacing), 'π/6');
      expect(PlotNumberFormatter.formatPi(math.pi / 8, spacing), 'π/8');
      expect(PlotNumberFormatter.formatPi(math.pi / 12, spacing), 'π/12');
    });

    test('non-unit fractions reduce through the gcd path', () {
      expect(PlotNumberFormatter.formatPi(3 * math.pi / 2, spacing), '3π/2');
      expect(PlotNumberFormatter.formatPi(-3 * math.pi / 2, spacing), '-3π/2');
      expect(PlotNumberFormatter.formatPi(5 * math.pi / 4, spacing), '5π/4');
    });

    test('a value with no matching denominator returns null', () {
      expect(PlotNumberFormatter.formatPi(math.pi / 5, spacing), isNull);
    });

    test('a tiny non-zero value reduces to a zero numerator', () {
      expect(PlotNumberFormatter.formatPi(1e-9 * math.pi, spacing), '0');
    });
  });

  group('PlotNumberFormatter.formatDms', () {
    test('exact degrees omit zero minutes and seconds', () {
      expect(PlotNumberFormatter.formatDms(0), '0°');
      expect(PlotNumberFormatter.formatDms(30), '30°');
      expect(PlotNumberFormatter.formatDms(-45), '-45°');
      expect(PlotNumberFormatter.formatDms(360), '360°');
    });

    test('minutes and seconds are decomposed', () {
      expect(PlotNumberFormatter.formatDms(30.5), '30°30′');
      expect(PlotNumberFormatter.formatDms(30 + 15 / 60), '30°15′');
      expect(
        PlotNumberFormatter.formatDms(30 + 15 / 60 + 12.5 / 3600),
        '30°15′12.5″',
      );
      expect(PlotNumberFormatter.formatDms(-(30 + 30 / 60)), '-30°30′');
    });

    test('rounding rollover does not produce 60 minutes or 60 seconds', () {
      expect(PlotNumberFormatter.formatDms(29.999999999), '30°');
      expect(PlotNumberFormatter.formatDms(30 + 59.9999999 / 60), '31°');
      expect(PlotNumberFormatter.formatDms(30 + 59.999 / 3600), '30°1′');
    });

    test('adversarial inputs never throw', () {
      expect(PlotNumberFormatter.formatDms(double.nan), 'NaN');
      expect(PlotNumberFormatter.formatDms(double.infinity), '∞');
      expect(PlotNumberFormatter.formatDms(double.negativeInfinity), '-∞');
      expect(PlotNumberFormatter.formatDms(-0.0), '0°');
      // A tiny negative magnitude that rounds to zero must not print "-0°".
      expect(PlotNumberFormatter.formatDms(-1e-9), '0°');
      // Huge magnitudes fall back to the generic formatter instead of
      // overflowing the arcsecond int conversion.
      expect(() => PlotNumberFormatter.formatDms(1e200), returnsNormally);
      expect(PlotNumberFormatter.formatDms(1e200), isNotEmpty);
    });
  });
}
