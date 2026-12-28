// Pure 1D scalar root-finding and extremum refinement kernels.
//
// Zero dependencies above L0 core/: linear interpolation, parabolic-vertex
// placement, Brent's root finder, and golden-section extremum search.

import 'dart:math' as math;

/// Vertex of the parabola through (`x0`, `y0`), (`x1`, `y1`), (`x2`, `y2`),
/// solved in middle-shifted coordinates for numerical hygiene. Returns the
/// middle sample on degenerate fits (repeated x, collinear points, or a vertex
/// outside the bracket — all signs the quadratic is a bad local model).
({double x, double y}) parabolicVertex(
  double x0,
  double y0,
  double x1,
  double y1,
  double x2,
  double y2,
) {
  final p = x1 - x0;
  final q = x2 - x1;
  if (!(p > 0) || !(q > 0)) return (x: x1, y: y1);
  final a = y0 - y1;
  final b = y2 - y1;
  final denom = p * q * (p + q);
  if (denom.abs() < 1e-24) return (x: x1, y: y1);
  final quadA = (a * q + b * p) / denom;
  if (quadA == 0) return (x: x1, y: y1);
  final linB = (quadA * p * p - a) / p;
  final h = -linB / (2 * quadA);
  if (h < -p || h > q) return (x: x1, y: y1);
  return (x: x1 + h, y: quadA * h * h + linB * h + y1);
}

/// Refines a bracketed root of [f] with Brent's method (bisection guarded
/// inverse quadratic interpolation) to [tolerance] (default `1e-12`).
///
/// [a] and [b] must bracket a sign change (`f(a) * f(b) < 0`). When the input
/// is degenerate (non-finite values, no sign change) the midpoint is returned
/// fail-soft so a malformed bracket can never poison a frame.
double brentRoot(
  double Function(double x) f,
  double a,
  double b, {
  double tolerance = 1e-12,
  int maxIterations = 60,
}) {
  if (!(tolerance > 0) || maxIterations <= 0) return (a + b) * 0.5;
  var fa = f(a);
  var fb = f(b);
  if (fa == 0) return a;
  if (fb == 0) return b;
  if (!fa.isFinite || !fb.isFinite || (fa > 0) == (fb > 0)) {
    return (a + b) * 0.5;
  }

  var c = a;
  var fc = fa;
  var d = b - a;
  var e = d;

  for (var iter = 0; iter < maxIterations; iter++) {
    if ((fb > 0 && fc > 0) || (fb < 0 && fc < 0)) {
      c = a;
      fc = fa;
      d = b - a;
      e = d;
    }
    if (fc.abs() < fb.abs()) {
      a = b;
      b = c;
      c = a;
      fa = fb;
      fb = fc;
      fc = fa;
    }
    final tol1 = 2 * 1e-15 * b.abs() + 0.5 * tolerance;
    final xm = 0.5 * (c - b);
    if (xm.abs() <= tol1 || fb == 0) return b;

    if (e.abs() >= tol1 && fa.abs() > fb.abs()) {
      final s = fb / fa;
      double p;
      double q;
      if (a == c) {
        p = 2 * xm * s;
        q = 1 - s;
      } else {
        q = fa / fc;
        final r = fb / fc;
        p = s * (2 * xm * q * (q - r) - (b - a) * (r - 1));
        q = (q - 1) * (r - 1) * (s - 1);
      }
      if (p > 0) q = -q;
      p = p.abs();
      final min1 = 3 * xm * q - (tol1 * q).abs();
      final min2 = (e * q).abs();
      if (2 * p < (min1 < min2 ? min1 : min2)) {
        e = d;
        d = p / q;
      } else {
        d = xm;
        e = d;
      }
    } else {
      d = xm;
      e = d;
    }

    a = b;
    fa = fb;
    b += d.abs() > tol1 ? d : (xm > 0 ? tol1 : -tol1);
    fb = f(b);
    if (fb == 0) return b;
    if (!fb.isFinite) return a;
  }
  return b;
}

/// Locates a local minimum of [f] in `[a, b]` with golden-section search to
/// [tolerance] (default `1e-10`). Returns `(x:, y:)` at the refined point.
///
/// Pass [maximize: true] to locate a maximum. Degenerate or non-finite input
/// returns the midpoint with its evaluated value (fail-soft).
({double x, double y}) goldenSectionExtremum(
  double Function(double x) f,
  double a,
  double b, {
  double tolerance = 1e-10,
  int maxIterations = 100,
  bool maximize = false,
}) {
  if (!(b > a) || !(tolerance > 0) || maxIterations <= 0) {
    final x = (a + b) * 0.5;
    return (x: x, y: f(x));
  }
  final phi = (math.sqrt(5) - 1) / 2;
  var c = b - phi * (b - a);
  var d = a + phi * (b - a);
  var fc = f(c);
  var fd = f(d);
  final sign = maximize ? -1.0 : 1.0;
  for (var iter = 0; iter < maxIterations && (b - a) > tolerance; iter++) {
    if (sign * fc < sign * fd) {
      b = d;
      d = c;
      fd = fc;
      c = b - phi * (b - a);
      fc = f(c);
    } else {
      a = c;
      c = d;
      fc = fd;
      d = a + phi * (b - a);
      fd = f(d);
    }
    if (!fc.isFinite || !fd.isFinite) {
      final x = (a + b) * 0.5;
      return (x: x, y: f(x));
    }
  }
  final x = (a + b) * 0.5;
  return (x: x, y: f(x));
}
