import 'dart:math' as math;

/// Pure helpers that pick a "nice" grid spacing (1, 2, 5 ×
/// 10^n) for a given world-space range and a target pixel
/// gap. Stateless; all methods are static.
class GridSpacingCalculator {
  static const double _defaultMinPixelGap = 120.0;

  /// Calculates optimal grid spacing for a given coordinate range span.
  ///
  /// When [pixelLength] is provided, the target grid count is derived from
  /// the pixel dimension divided by [minPixelGap], ensuring lines are never
  /// too cramped or too sparse regardless of viewport size.
  /// Falls back to ~10 lines when [pixelLength] is omitted.
  ///
  /// Returns `1.0` for degenerate inputs (non-positive, NaN, or
  /// infinite [range]) and for results that collapse to a
  /// non-positive or non-finite spacing (extreme subnormal ranges
  /// whose `10^exponent` underflows to zero). Valid calculations
  /// always return a positive "nice" number, so `1.0` is an
  /// unambiguous failure sentinel — but treat it as a fallback,
  /// not a measurement: callers must not infer the range from it.
  static double calculateOptimalSpacing(
    double range, {
    double? pixelLength,
    double minPixelGap = _defaultMinPixelGap,
  }) {
    if (range <= 0 || range.isNaN || !range.isFinite) return 1.0;

    final double targetGridCount = pixelLength != null
        ? (pixelLength / minPixelGap).clamp(4.0, 30.0)
        : 10.0;

    double roughSpacing = range / targetGridCount;

    final double exponent = (math.log(roughSpacing) / math.ln10)
        .floor()
        .toDouble();
    final double base = math.pow(10, exponent).toDouble();

    final double result;
    if (roughSpacing / base < 1.5) {
      result = base;
    } else if (roughSpacing / base < 3.5) {
      result = 2 * base;
    } else if (roughSpacing / base < 7.5) {
      result = 5 * base;
    } else {
      result = 10 * base;
    }
    // `base` underflows to 0.0 for extreme subnormal ranges
    // (e.g. `range = 5e-323`), which would return 0.0 — an
    // ambiguous spacing that divides by zero downstream. Clamp any
    // non-positive or non-finite outcome to the 1.0 sentinel.
    if (result <= 0 || !result.isFinite) return 1.0;
    return result;
  }

  /// Picks a π-aligned major grid spacing (from `π/12, π/6, π/4, π/2, π`
  /// below `π`, or `(1, 2, 5 × 10^n)·π` above `π`) matching [targetStep].
  ///
  /// When zoomed far past `π/16`, falls back to [fallbackDecimal] (or decimal
  /// [calculateOptimalSpacing]) so axes still render legible fine ticks.
  static double calculatePiSpacing(
    double targetStep, {
    double? fallbackDecimal,
  }) {
    if (!targetStep.isFinite || targetStep <= 0) return math.pi;
    final targetInPi = targetStep / math.pi;
    if (targetInPi < 1.0 / 16.0) {
      if (fallbackDecimal != null &&
          fallbackDecimal.isFinite &&
          fallbackDecimal > 0) {
        return fallbackDecimal;
      }
      return calculateOptimalSpacing(targetStep * 10);
    }
    if (targetInPi < 1.0) {
      if (targetInPi < 1.0 / 9.0) return math.pi / 12;
      if (targetInPi < 5.0 / 24.0) return math.pi / 6;
      if (targetInPi < 3.0 / 8.0) return math.pi / 4;
      if (targetInPi < 3.0 / 4.0) return math.pi / 2;
      return math.pi;
    }

    final exponent = (math.log(targetInPi) / math.ln10).floor().toDouble();
    final base = math.pow(10, exponent).toDouble();
    final ratio = targetInPi / base;
    final double snappedInPi;
    if (ratio < 1.5) {
      snappedInPi = base;
    } else if (ratio < 3.5) {
      snappedInPi = 2 * base;
    } else if (ratio < 7.5) {
      snappedInPi = 5 * base;
    } else {
      snappedInPi = 10 * base;
    }
    final result = snappedInPi * math.pi;
    if (!result.isFinite || result <= 0) return math.pi;
    return result;
  }

  /// Calculates the optimal number of minor subdivisions for a given major spacing.
  ///
  /// - Spacing like 1, 10, 100 uses 5 subdivisions (steps of 0.2, 2, 20)
  /// - Spacing like 2, 20, 200 uses 4 subdivisions (steps of 0.5, 5, 50)
  /// - Spacing like 5, 50, 500 uses 5 subdivisions (steps of 1, 10, 100)
  static int calculateMinorSubdivisions(double majorSpacing) {
    if (majorSpacing <= 0 || majorSpacing.isNaN || !majorSpacing.isFinite) {
      return 4; // fallback
    }

    final double exponent = (math.log(majorSpacing) / math.ln10)
        .floor()
        .toDouble();
    final double base = math.pow(10, exponent).toDouble();

    // Normalize majorSpacing to [1, 10)
    final double normalized = majorSpacing / base;

    // Allow small epsilon due to floating point math
    if ((normalized - 1.0).abs() < 1e-5) {
      return 5;
    } else if ((normalized - 2.0).abs() < 1e-5) {
      return 4;
    } else if ((normalized - 5.0).abs() < 1e-5) {
      return 5;
    } else if ((normalized - 10.0).abs() < 1e-5) {
      return 5;
    } else {
      // fallback
      return 4;
    }
  }

  /// Picks a power-of-10 grid spacing for a log-scaled axis given
  /// the linear [min] and [max] of the visible range. Returns
  /// `10^k` for some integer `k`, chosen so consecutive decade
  /// grid lines stay at least [minPixelGap] pixels apart on screen.
  ///
  /// Pass the post-pan/zoom log-safe bounds (`min > 0`, `max > 0`).
  /// Returns `1.0` when bounds are degenerate or non-positive so the
  /// grid renderer still has a sane value to work with.
  static double calculateLogDecadeSpacing(
    double min,
    double max, {
    double? pixelLength,
    double minPixelGap = _defaultMinPixelGap,
  }) {
    if (min <= 0 || max <= 0 || !min.isFinite || !max.isFinite) return 1.0;
    if (max <= min) return 1.0;

    final double decadeSpan =
        (math.log(max) / math.ln10) - (math.log(min) / math.ln10);
    if (!decadeSpan.isFinite || decadeSpan <= 0) return 1.0;

    final double targetDecades = pixelLength != null
        ? (pixelLength / minPixelGap).clamp(2.0, 30.0)
        : 5.0;
    final double decadesPerTick = decadeSpan / targetDecades;
    if (decadesPerTick <= 0 || !decadesPerTick.isFinite) return 1.0;

    final double exponent = decadesPerTick.ceil().toDouble();
    return math.pow(10, exponent).toDouble();
  }
}
