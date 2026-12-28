import 'dart:math' as math;

import 'guards.dart';

/// Log-scale and pan/zoom math used across the plotter for axes, viewports,
/// and grid generation. Centralized here so the lower clamp, the inverse, and
/// the decade lookup all stay in sync.
class Transforms {
  Transforms._();

  /// Applies zoom and pan to a `[min, max]` range, returning the
  /// adjusted bounds. On a logarithmic axis the range is one of exponents.
  static ({double min, double max}) applyZoomPan(
    double min,
    double max,
    double zoom,
    double pan,
  ) {
    // A zero/non-finite zoom divides into an Inf/NaN range that collapses
    // every downstream projection to a flat line or NaN canvas coords.
    if (!isUsableZoom(zoom)) return (min: min, max: max);
    final double center = (min + max) / 2;
    final double range = (max - min) / zoom;
    return (min: center - range / 2 + pan, max: center + range / 2 + pan);
  }

  /// Exponents that a logarithmic axis from [min] to [max] spans.
  ///
  /// A logarithmic axis has no place for zero or negative bounds. Such a lower
  /// bound becomes three decades below [max], and a viewport without any
  /// positive part shows 1 to 10.
  static ({double min, double max}) logBounds(double min, double max) {
    if (max.isNaN || max <= 0) return (min: 0, max: 1);
    final high = log10(math.min(max, double.maxFinite));
    final low = min > 0 ? log10(min) : high - 3;
    // The smallest doubles are too close to zero for three decades below.
    return low < high
        ? (min: math.max(low, -323), max: high)
        : (min: high - 1, max: high);
  }

  /// log10 of [v], clamped at [minValue] to keep the math defined for
  /// transient non-positive values (e.g. mid-gesture viewport bounds).
  ///
  /// All call sites share `1e-10` as the floor.
  static double logSafe(double v, {double minValue = 1e-10}) =>
      math.log(math.max(v, minValue)) / math.ln10;

  /// log10 of [v] without any clamping. Caller must guarantee [v] > 0.
  /// Used for sub-decade values like `log10(2)`..`log10(9)` in the
  /// log grid renderer.
  static double log10(double v) => math.log(v) / math.ln10;

  /// Inverse of [log10]: returns `10^v`. Used to convert back from the
  /// log-scaled world coordinates to the user-facing linear value.
  static double pow10(double v) => math.pow(10.0, v).toDouble();
}
