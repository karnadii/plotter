// Riemann-sum sampling kernel.
//
// Pure, allocation-light helpers that turn a scalar function on `[a, b]` into
// a row of rectangles (and their summed area). Shared by integral shading and
// any numeric-integration preview so left / right / midpoint / trapezoidal
// rules all have one definition. Fail-soft by construction: malformed bounds,
// partition counts, or non-finite function values never poison a frame.

/// Selects which point of each partition supplies the rectangle height.
enum RiemannMethod {
  /// Evaluate at the left endpoint of the partition.
  left,

  /// Evaluate at the right endpoint of the partition.
  right,

  /// Evaluate at the midpoint of the partition.
  midpoint,

  /// Use the mean of the two endpoint values (trapezoid top edge).
  trapezoidal,
}

/// One immutable rectangle of a Riemann partition.
///
/// A rectangle spans `[left, right]` on the x-axis. [height] is the value used
/// for the area contribution; [sampleX] is the abscissa representing the
/// partition and [sampleY] is the function value at that abscissa. For the
/// [RiemannMethod.trapezoidal] rule [height] is the endpoint average while
/// [sampleY] is `f(sampleX)` at the partition centre, so the two may differ.
final class RiemannRectangle {
  /// Creates a rectangle with the given geometry and sampling metadata.
  const RiemannRectangle({
    required this.left,
    required this.right,
    required this.height,
    required this.method,
    required this.sampleX,
    required this.sampleY,
  });

  /// Left x-coordinate of the partition (inclusive).
  final double left;

  /// Right x-coordinate of the partition (inclusive).
  final double right;

  /// Representative height used for the rectangle's area.
  final double height;

  /// The rule that produced this rectangle.
  final RiemannMethod method;

  /// Abscissa at which the partition is represented.
  final double sampleX;

  /// Function value at [sampleX], fail-soft zero when non-finite.
  final double sampleY;
}

/// Returns true when the integration request `[a, b]` with [partitionCount]
/// partitions is well formed (finite bounds, `a < b`, positive count).
bool _isValidRequest(double a, double b, int partitionCount) {
  if (partitionCount < 1) return false;
  if (!a.isFinite || !b.isFinite) return false;
  return a < b;
}

/// Evaluates [f] at [x], mapping non-finite results (and thrown errors) to 0.
double _safeEval(double Function(double) f, double x) {
  try {
    final value = f(x);
    return value.isFinite ? value : 0.0;
  } catch (_) {
    return 0.0;
  }
}

/// Trapezoid height: mean of the two endpoint values, or 0 when either is
/// non-finite (or the mean overflows).
double _trapezoidHeight(double Function(double) f, double left, double right) {
  try {
    final fl = f(left);
    final fr = f(right);
    if (!fl.isFinite || !fr.isFinite) return 0.0;
    final mean = (fl + fr) * 0.5;
    return mean.isFinite ? mean : 0.0;
  } catch (_) {
    return 0.0;
  }
}

/// Builds one [RiemannRectangle] per partition of `[a, b]` using [method].
///
/// The partition width is `(b - a) / partitionCount`; the final rectangle is
/// snapped to exactly [b] so the domain endpoints are represented precisely.
/// For [RiemannMethod.left], [RiemannMethod.right], and
/// [RiemannMethod.midpoint] the height is `f(sampleX)`. For
/// [RiemannMethod.trapezoidal] it is the endpoint average and `sampleX` is the
/// partition centre. Non-finite function values become height `0`.
///
/// Returns an empty list (never throws) when the bounds are non-finite, `a` is
/// not strictly less than `b`, or [partitionCount] is less than one.
List<RiemannRectangle> buildRiemannRectangles(
  double Function(double) f,
  double a,
  double b,
  int partitionCount,
  RiemannMethod method,
) {
  if (!_isValidRequest(a, b, partitionCount)) return const <RiemannRectangle>[];

  final width = (b - a) / partitionCount;
  final rectangles = <RiemannRectangle>[];

  for (var i = 0; i < partitionCount; i++) {
    final left = a + i * width;
    final right = i == partitionCount - 1 ? b : a + (i + 1) * width;
    final centre = (left + right) * 0.5;

    final sampleX = switch (method) {
      RiemannMethod.left => left,
      RiemannMethod.right => right,
      RiemannMethod.midpoint => centre,
      RiemannMethod.trapezoidal => centre,
    };
    final sampleY = _safeEval(f, sampleX);
    final height = method == RiemannMethod.trapezoidal
        ? _trapezoidHeight(f, left, right)
        : sampleY;

    rectangles.add(
      RiemannRectangle(
        left: left,
        right: right,
        height: height,
        method: method,
        sampleX: sampleX,
        sampleY: sampleY,
      ),
    );
  }

  return rectangles;
}

/// Approximates the integral of [f] over `[a, b]` with [partitionCount]
/// rectangles using [method].
///
/// The result is the sum of each rectangle's width times its height. Returns
/// `double.nan` (never throws) when the bounds are non-finite, `a` is not
/// strictly less than `b`, or [partitionCount] is less than one.
double riemannSum(
  double Function(double) f,
  double a,
  double b,
  int partitionCount,
  RiemannMethod method,
) {
  if (!_isValidRequest(a, b, partitionCount)) return double.nan;

  var total = 0.0;
  for (final rectangle in buildRiemannRectangles(
    f,
    a,
    b,
    partitionCount,
    method,
  )) {
    total += (rectangle.right - rectangle.left) * rectangle.height;
  }
  return total;
}
