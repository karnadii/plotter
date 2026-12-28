import 'dart:math' as math;

/// Static helpers for turning raw `double` axis values into
/// the short, human-readable tick labels that appear on a
/// [Plot].
///
/// Use [format] for general numbers, [formatPi] when an axis
/// tick falls on a multiple of π (radians mode only), and
/// `formatScientific` for very large or very small magnitudes.
abstract final class PlotNumberFormatter {
  static const _superscriptDigits = [
    '⁰',
    '¹',
    '²',
    '³',
    '⁴',
    '⁵',
    '⁶',
    '⁷',
    '⁸',
    '⁹',
  ];

  static final RegExp _trailingZeros = RegExp(r'0+$');
  static final RegExp _trailingDot = RegExp(r'\.$');

  /// Formats a log-space decade value (e.g. `2` for `10²`) as the
  /// human-readable tick label `10^n`. Negative exponents render
  /// with the same Unicode superscript minus sign used by
  /// `_toSuperscriptInt`.
  static String formatLogDecade(int logExponent) {
    return '10${_toSuperscriptInt(logExponent)}';
  }

  /// Formats [value] as a short, human-readable tick label.
  ///
  /// Uses [gridSpacing] to choose the precision; switches to
  /// scientific notation for very large or very small values. Pass [largest],
  /// the largest magnitude on the same axis, to give all its labels one style:
  /// `2×10⁵` next to `1×10⁶` instead of `200000`.
  static String format(double value, {double? gridSpacing, double? largest}) {
    if (value.isNaN) return 'NaN';
    if (value.isInfinite) return value.isNegative ? '-∞' : '∞';
    if (value == 0) return '0';

    final absValue = value.abs();

    final magnitude = largest == null || !_isUsable(largest)
        ? absValue
        : math.max(absValue, largest);

    if (magnitude >= 1e6 || magnitude < 1e-4) {
      // Neighbouring ticks must read differently. When telling them apart
      // takes more than three decimals in the mantissa (1234567 against
      // 1234568), the plain number is the shorter and clearer label.
      final digits = gridSpacing == null || !_isUsable(gridSpacing)
          ? 2
          : _mantissaDecimals(magnitude, gridSpacing);
      if (digits <= 3 || magnitude < 1e-4 || magnitude >= 1e15) {
        return _formatScientific(value, decimals: digits.clamp(2, 12));
      }
    }

    String formatted;

    if (gridSpacing != null) {
      formatted = value.toStringAsFixed(precisionForSpacing(gridSpacing));
    } else {
      if (absValue >= 1000) {
        formatted = value.toStringAsFixed(0);
      } else if (absValue >= 10) {
        formatted = value.toStringAsFixed(1);
      } else if (absValue >= 1) {
        formatted = value.toStringAsFixed(2);
      } else {
        formatted = value.toStringAsFixed(3);
      }
    }

    if (formatted.contains('.')) {
      formatted = formatted.replaceAll(_trailingZeros, '');
      formatted = formatted.replaceAll(_trailingDot, '');
    }

    return formatted;
  }

  /// Decimals used when formatting a tick value for a grid with
  /// the given major [spacing]. Shared with `GridSpacingCalculator`
  /// so tick labels and spacing choices agree on precision: the
  /// 1/2/5×10ⁿ ladder needs two decimals at unit spacing, one at
  /// ten, and none at a hundred.
  static int precisionForSpacing(double spacing) {
    if (spacing >= 100) return 0;
    if (spacing >= 10) return 1;
    if (spacing >= 1) return 2;
    if (spacing >= 0.1) return 3;
    if (!_isUsable(spacing)) return 4;
    // Two digits past the leading digit of the step, so 0.0002 and 0.00025
    // both keep their neighbours apart.
    return (2 - _exponentOf(spacing)).clamp(4, 20);
  }

  static bool _isUsable(double spacing) => spacing.isFinite && spacing > 0;

  /// Decimal exponent of a positive [value]: 2 for 100, -3 for 0.005.
  ///
  /// The logarithm of an exact power of ten can come out just below the
  /// integer, which would turn 1000 into "10×10²".
  static int _exponentOf(double value) {
    final log = math.log(value) / math.ln10;
    final nearest = log.round();
    if ((log - nearest).abs() < 1e-9) return nearest;
    return log.floor();
  }

  /// Mantissa decimals that keep ticks [spacing] apart readable next to
  /// [value]. Steps like 2.5 need one more than steps like 2.
  static int _mantissaDecimals(double value, double spacing) {
    final exponent = _exponentOf(spacing);
    final mantissa = spacing / math.pow(10.0, exponent);
    final extra = (mantissa - mantissa.roundToDouble()).abs() < 1e-9 ? 0 : 1;
    return math.max(0, _exponentOf(value) - exponent + extra);
  }

  static String _formatScientific(double value, {int decimals = 2}) {
    final absValue = value.abs();
    // Below the smallest normal double the power of ten itself loses digits.
    if (absValue < 2.3e-308) return value.toString();
    var exp = _exponentOf(absValue);
    // `10.0` (not `10`): an int base with a large int exponent
    // overflows int64 and wraps, so values >= 1e19 formatted as
    // garbage. A double base keeps the full double range.
    final scale = math.pow(10.0, decimals);
    String mantissaStr;
    var rounded = (value / math.pow(10.0, exp) * scale).roundToDouble() / scale;
    // 9.999 rounds up to 10: carry into the exponent instead of "10×10⁸".
    if (rounded.abs() >= 10) {
      exp += 1;
      rounded = (value / math.pow(10.0, exp) * scale).roundToDouble() / scale;
    }
    // Fail-soft on non-finite intermediates. The fixed-point path
    // below calls `toStringAsFixed`, which throws on Infinity/NaN —
    // return the engine-style fallback (`value.toString()`) instead
    // so a subnormal or overflowed tick still renders something.
    if (!rounded.isFinite) return value.toString();
    if (rounded == rounded.roundToDouble()) {
      mantissaStr = rounded.toInt().toString();
    } else {
      mantissaStr = rounded.toStringAsFixed(decimals);
      mantissaStr = mantissaStr.replaceAll(_trailingZeros, '');
      mantissaStr = mantissaStr.replaceAll(_trailingDot, '');
    }

    if (exp == 0) return mantissaStr;

    final expStr = _toSuperscriptInt(exp);
    return '$mantissaStr×10$expStr';
  }

  static String _toSuperscriptInt(int n) {
    if (n == 0) return _superscriptDigits[0];
    // Fixed-size digit buffer: at most 19 decimal digits for a 64-bit
    // int plus a sign slot. Writes most-significant-first with an
    // index walk — no split/reverse/join allocation churn on the
    // tick-label hot path.
    const maxDigits = 19;
    final digits = List<int>.filled(maxDigits, 0);
    final negative = n < 0;
    var abs = n.abs();
    var count = 0;
    while (abs > 0) {
      digits[count++] = abs % 10;
      abs ~/= 10;
    }
    final buffer = StringBuffer();
    if (negative) buffer.write('⁻');
    for (var i = count - 1; i >= 0; i--) {
      buffer.write(_superscriptDigits[digits[i]]);
    }
    return buffer.toString();
  }

  /// Formats [value] as a π-fraction string (e.g. "π/2", "3π")
  /// when [gridSpacing] indicates π-based tick placement.
  /// Returns `null` if the value is not a clean multiple of π.
  static String? formatPi(double value, double gridSpacing) {
    // A non-finite value would make ratio infinite and the fraction
    // formatter's round() throw; a non-finite/useless spacing cannot form a
    // pi-aligned grid. Both fall back to "no pi label".
    if (!value.isFinite || !gridSpacing.isFinite || gridSpacing <= 0) {
      return null;
    }
    if (value == 0) return '0';

    final double ratio = value / math.pi;
    final double spacingRatio = gridSpacing / math.pi;

    final bool spacingIsPiMultiple = _isCloseToFraction(spacingRatio);
    if (!spacingIsPiMultiple) return null;

    return _formatPiFraction(ratio);
  }

  /// Denominators shared by the spacing gate ([_isCloseToFraction]) and
  /// the fraction formatter ([_formatPiFraction]). A single list keeps
  /// the two in agreement — a tick spacing that qualifies (e.g. π/8)
  /// must also be formattable.
  static const List<int> _piDenominators = [1, 2, 3, 4, 6, 8, 12];

  static bool _isCloseToFraction(double v) {
    for (final d in _piDenominators) {
      final rounded = (v * d).roundToDouble() / d;
      // Relative tolerance: an absolute 1e-6 is impossibly tight for
      // large multiples (e.g. 1000π/…) while fine near zero.
      final tolerance = 1e-6 * math.max(1.0, v.abs());
      if ((v - rounded).abs() < tolerance) return true;
    }
    return false;
  }

  static String? _formatPiFraction(double ratio) {
    // Relative tolerance matching _isCloseToFraction: the gate and the
    // formatter must agree, or large multiples pass the gate but format
    // to null.
    for (final d in _piDenominators) {
      final scaled = ratio * d;
      // Huge-but-finite values can overflow the product before round().
      if (!scaled.isFinite) continue;
      final numerator = scaled.round();
      final tolerance = 1e-6 * math.max(1.0, scaled.abs());
      if ((scaled - numerator).abs() < tolerance) {
        if (numerator == 0) return '0';
        final g = _gcd(numerator.abs(), d);
        final n = numerator ~/ g;
        final dn = d ~/ g;

        if (dn == 1) {
          if (n == 1) return 'π';
          if (n == -1) return '-π';
          return '$nπ';
        }
        final sign = n < 0 ? '-' : '';
        final absN = n.abs();
        // ignore: unnecessary_brace_in_string_interps
        if (absN == 1) return '${sign}π/$dn';
        return '$sign$absNπ/$dn';
      }
    }
    return null;
  }

  /// Formats an angle in decimal degrees as `D°M′S″`.
  ///
  /// Minutes and seconds are omitted when zero, so exact degrees render as
  /// `30°` and a half-degree as `30°30′`. Seconds keep at most two decimals.
  /// Non-finite inputs reuse the [format] sentinels; very large magnitudes
  /// fall back to [format] so the arcsecond decomposition cannot overflow
  /// a 64-bit integer.
  static String formatDms(double degrees) {
    if (degrees.isNaN) return 'NaN';
    if (degrees.isInfinite) return degrees.isNegative ? '-∞' : '∞';
    if (degrees == 0) return '0°';

    final negative = degrees < 0;
    final magnitude = degrees.abs();
    if (magnitude >= 1e9) return format(degrees);

    // Round to 0.01″ first so a value like 29.999999999 becomes 30°, then
    // decompose the already-rounded total instead of accumulating drift.
    final totalSeconds = (magnitude * 360000).round() / 100;
    final wholeDegrees = (totalSeconds / 3600).floor();
    final remainder = totalSeconds - wholeDegrees * 3600;
    final minutes = (remainder / 60).floor();
    final seconds = remainder - minutes * 60;

    final sign = negative ? '-' : '';
    // A tiny negative magnitude can round to zero components; never emit
    // "-0°" for it.
    if (wholeDegrees == 0 && minutes == 0 && seconds == 0) return '0°';
    if (minutes == 0 && seconds == 0) return '$sign$wholeDegrees°';
    final secondsText = seconds == seconds.roundToDouble()
        ? seconds.toInt().toString()
        : seconds
              .toStringAsFixed(2)
              .replaceAll(_trailingZeros, '')
              .replaceAll(_trailingDot, '');
    if (seconds == 0) return '$sign$wholeDegrees°$minutes′';
    return '$sign$wholeDegrees°$minutes′$secondsText″';
  }

  /// Formats [value] with at most [decimals] decimals and no zeros at the end:
  /// `2`, `0.5`, `1.33`.
  static String formatRounded(double value, {int decimals = 2}) {
    if (!value.isFinite) return format(value);
    var text = value.toStringAsFixed(decimals);
    if (decimals > 0) {
      text = text.replaceAll(_trailingZeros, '').replaceAll(_trailingDot, '');
    }
    return text == '-0' ? '0' : text;
  }

  static int _gcd(int a, int b) {
    while (b != 0) {
      final t = b;
      b = a % b;
      a = t;
    }
    return a;
  }
}
