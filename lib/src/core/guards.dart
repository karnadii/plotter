/// Shared numeric guards for the paint and sampling hot paths.
///
/// Grid/tick spacing flows in from user configuration (`AxisStyle.step`,
/// computed "nice" steps) and from viewport math that can yield zero,
/// `NaN`, or infinity on degenerate viewports. Calling `.floor()`/`.round()`
/// on such values throws (`UnsupportedError` for NaN, and `Infinity.floor()`
/// throws too), and `double.clamp(min, max)` throws `ArgumentError` when
/// `min > max` (e.g. a tooltip wider than a tiny data rect). These helpers
/// centralize the checks so every renderer applies the same policy.
library;

import 'dart:math' as math;

import 'enums.dart';

/// Whether [spacing] is usable as a grid/tick divisor: finite and positive.
///
/// Covers `0` (division by zero → `Infinity.round()` throws), negative
/// steps, `NaN` (`NaN <= 0` is false, so plain `<= 0` checks miss it), and
/// infinities.
bool isUsableSpacing(double spacing) => spacing.isFinite && spacing > 0;

/// Number of grid/tick intervals between [start] and [max], clamped to
/// `0..10000`. Non-finite quotients yield 0 instead of throwing in `round()`.
int gridLineCount(double start, double max, double step) {
  if (!isUsableSpacing(step) || !start.isFinite || !max.isFinite) return 0;
  final quotient = (max - start) / step;
  if (!quotient.isFinite) return 0;
  return quotient.round().clamp(0, 10000);
}

/// Positions a tooltip of size [size] along one axis inside
/// `[edge, farEdge]` with a 4px margin.
///
/// When the tooltip fits, [pos] is clamped into the padded range. When it
/// is wider than the available space (`min > max`, where `clamp` would
/// throw `ArgumentError`), the tooltip is centered so it overflows both
/// sides equally instead of crashing. A non-finite [pos] snaps to the
/// near edge.
double clampTooltip(double pos, double edge, double farEdge, double size) {
  final min = edge + 4.0;
  final max = farEdge - size - 4.0;
  if (!pos.isFinite) return min;
  if (min > max) return (edge + farEdge - size) / 2.0;
  return pos.clamp(min, max);
}

/// Whether [zoom] is a usable zoom level: finite and positive.
///
/// Guards `clamp`, right-axis range math, and series-transform
/// scaling against `0` (→ `Infinity` ranges), negatives, and NaN.
bool isUsableZoom(double zoom) => zoom.isFinite && zoom > 0;

/// Whether the world point ([x], [y]) is representable on log-scaled
/// axes: a logarithmic axis cannot show non-positive coordinates.
///
/// Unrepresentable samples must be marked invalid or skipped at SAMPLE
/// time — downstream `mapX`/`mapY` clamp them to a sentinel edge, which
/// renders as a streak along the plot border instead of a gap.
bool isLogRepresentable({
  required bool logX,
  required bool logY,
  required double x,
  required double y,
}) => (!logX || x > 0) && (!logY || y > 0);

/// Whether the world point ([x], [y]) is plottable on the given scales:
/// a logarithmic axis cannot show non-positive coordinates.
///
/// Non-throwing predicate for RENDER-time guards (sampling time should use
/// [isLogRepresentable] with precomputed bools instead). NaN is representable
/// by this predicate — pair with an `isFinite` check (as every call site
/// does) when NaN must also be skipped.
bool isPlottableOnScales({
  required ScaleType xScale,
  required ScaleType yScale,
  required double x,
  required double y,
}) =>
    (xScale != ScaleType.logarithmic || x > 0) &&
    (yScale != ScaleType.logarithmic || y > 0);

/// Geometric interpolation for log-axis sampling walks: uniform in log
/// space so every decade receives equal samples. A linear walk over a
/// log viewport (e.g. `1..1000`) starves low decades while oversampling
/// high ones.
///
/// Non-positive [lo] is floored to `1e-300` (log axes with `xMin <= 0`
/// are user error, warned at config-update time); a non-positive [hi]
/// yields [lo] and the caller marks the samples unrepresentable.
double geometricLerp(double lo, double hi, double t) {
  const floor = 1e-300;
  final loSafe = lo <= 0 ? floor : lo;
  if (hi <= 0) return loSafe;
  return math.exp(math.log(loSafe) + (math.log(hi) - math.log(loSafe)) * t);
}
