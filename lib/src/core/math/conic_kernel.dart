import 'dart:math' as math;
import 'dart:ui';

import '../plot_conic.dart';

/// One connected piece of a conic, as a curve over all real numbers.
final class ConicBranch {
  const ConicBranch._(
    this.at,
    this._parameterOf, {
    this.closed = false,
    this.extent = const [0],
  });

  /// The point at a parameter value.
  final Offset Function(double t) at;

  /// The parameter of a point on the conic, or `null` when the point belongs to
  /// another branch.
  final double? Function(Offset point) _parameterOf;

  /// Whether the branch is an ellipse, which repeats after a full turn.
  final bool closed;

  /// Parameters of points that show what is typical of the branch: all of an
  /// ellipse, and the bend of a parabola or a hyperbola.
  final List<double> extent;

  /// The parts of this branch inside [view], as parameter intervals.
  List<(double, double)> within(PlotConic conic, Rect view) {
    final crossings = [
      for (final p in _edgeCrossings(conic, view)) ?_parameterOf(p),
    ]..sort();
    if (crossings.isEmpty) {
      return closed && _holds(view, at(0)) ? [(0, 2 * math.pi)] : const [];
    }
    if (closed) crossings.add(crossings.first + 2 * math.pi);
    return [
      for (var i = 1; i < crossings.length; i++)
        if (crossings[i - 1] < crossings[i] &&
            _holds(view, at((crossings[i - 1] + crossings[i]) / 2)))
          (crossings[i - 1], crossings[i]),
    ];
  }
}

bool _holds(Rect view, Offset p) =>
    p.dx >= view.left &&
    p.dx <= view.right &&
    p.dy >= view.top &&
    p.dy <= view.bottom;

/// Where [conic] crosses the four lines along the edges of [view].
Iterable<Offset> _edgeCrossings(PlotConic conic, Rect view) sync* {
  final PlotConic(:a, :b, :c, :d, :e, :f) = conic;
  for (final x in [view.left, view.right]) {
    for (final y in _roots(c, b * x + e, a * x * x + d * x + f)) {
      yield Offset(x, y);
    }
  }
  for (final y in [view.top, view.bottom]) {
    for (final x in _roots(a, b * y + d, c * y * y + e * y + f)) {
      yield Offset(x, y);
    }
  }
}

/// The real roots of `a*x^2 + b*x + c`, without losing digits when `b*b` is
/// much larger than `4*a*c`.
List<double> _roots(double a, double b, double c) {
  final discriminant = b * b - 4 * a * c;
  if (discriminant < 0) return const [];
  final q = -(b + (b < 0 ? -1 : 1) * math.sqrt(discriminant)) / 2;
  return [
    if (a != 0) q / a,
    if (q != 0) c / q,
  ].where((root) => root.isFinite).toList();
}

/// The connected pieces of [conic]: one for an ellipse or a parabola, two for a
/// hyperbola, one or two when it falls apart into lines, none for a point or
/// nothing.
List<ConicBranch> conicBranches(PlotConic conic) {
  final PlotConic(:a, :b, :c, :d, :e, :f) = conic;
  final size = [a, b, c].map((k) => k.abs()).reduce(math.max);
  if (![a, b, c, d, e, f].every((k) => k.isFinite)) return const [];
  if (size <= 1e-12 * math.max(d.abs(), e.abs())) return [?_line(d, e, f)];
  if (size == 0) return const [];

  // The two directions in which the quadratic part has no mixed term.
  final turn = math.atan2(b, a - c) / 2;
  final u = Offset(math.cos(turn), math.sin(turn));
  final v = Offset(-u.dy, u.dx);
  final middle = (a + c) / 2;
  final spread = Offset(a - c, b).distance / 2;
  final (p, q) = (middle + spread, middle - spread);

  final determinant = a * c - b * b / 4;
  if (determinant.abs() <= 1e-12 * size * size) {
    return p.abs() > q.abs()
        ? _parabola(p, v, u, d, e, f)
        : _parabola(q, u, v, d, e, f);
  }

  final center =
      Offset(b * e / 2 - c * d, b * d / 2 - a * e) / (2 * determinant);
  // p X^2 + q Y^2 = rest, around the center along u and v.
  final rest = -(f + (d * center.dx + e * center.dy) / 2);
  final terms = f.abs() + (d * center.dx).abs() + (e * center.dy).abs();
  if (rest.abs() <= 1e-12 * terms) {
    if (p * q > 0) return const [];
    final way = math.sqrt(-p / q);
    return [_through(center, u + v * way), _through(center, u - v * way)];
  }
  final (alongU, alongV) = (rest / p, rest / q);
  if (alongU < 0 && alongV < 0) return const [];
  if (alongU > 0 && alongV > 0) {
    return [_ellipse(center, u * math.sqrt(alongU), v * math.sqrt(alongV))];
  }
  final (axis, other) = alongU > 0
      ? (u * math.sqrt(alongU), v * math.sqrt(-alongV))
      : (v * math.sqrt(alongV), u * math.sqrt(-alongU));
  return [_hyperbola(center, axis, other), _hyperbola(center, -axis, other)];
}

double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

ConicBranch _ellipse(Offset center, Offset axis1, Offset axis2) =>
    ConicBranch._(
      (t) => center + axis1 * math.cos(t) + axis2 * math.sin(t),
      (p) => math.atan2(
        _dot(p - center, axis2) / axis2.distanceSquared,
        _dot(p - center, axis1) / axis1.distanceSquared,
      ),
      closed: true,
      extent: [for (var i = 0; i < 64; i++) i * math.pi / 32],
    );

ConicBranch _hyperbola(Offset center, Offset axis, Offset other) =>
    ConicBranch._(
      (t) => center + axis * _cosh(t) + other * _sinh(t),
      (p) => _dot(p - center, axis) < 0
          ? null
          : _asinh(_dot(p - center, other) / other.distanceSquared),
      extent: const [-1.5, 0, 1.5],
    );

double _cosh(double t) => (math.exp(t) + math.exp(-t)) / 2;
double _sinh(double t) => (math.exp(t) - math.exp(-t)) / 2;
double _asinh(double y) => y.sign * math.log(y.abs() + math.sqrt(y * y + 1));

/// `k Y^2 + (d, e) . P + f = 0`, with Y measured along [across].
List<ConicBranch> _parabola(
  double k,
  Offset along,
  Offset across,
  double d,
  double e,
  double f,
) {
  final slope = Offset(d, e);
  final (bend, shift) = (_dot(slope, along), _dot(slope, across));
  if (bend.abs() <= 1e-12 * slope.distance) {
    // Nothing moves along the axis: two parallel lines, or one, or none.
    return [
      for (final y in _roots(k, shift, f).toSet()) _through(across * y, along),
    ];
  }
  final vertex = -shift / (2 * k);
  final focal = (bend / k).abs() / 4;
  return [
    ConicBranch._(
      (y) => across * y - along * (((k * y + shift) * y + f) / bend),
      (p) => _dot(p, across),
      extent: [vertex - 4 * focal, vertex, vertex + 4 * focal],
    ),
  ];
}

/// `d*x + e*y + f = 0`, or nothing when it doesn't depend on x and y.
ConicBranch? _line(double d, double e, double f) {
  final normal = Offset(d, e);
  if (normal == Offset.zero) return null;
  return _through(normal * (-f / normal.distanceSquared), Offset(-e, d));
}

ConicBranch _through(Offset start, Offset direction) {
  final unit = direction / direction.distance;
  return ConicBranch._((t) => start + unit * t, (p) {
    final way = p - start;
    final along = _dot(way, unit);
    // The other line of the pair meets the view too.
    return (way - unit * along).distance > 1e-6 * (1 + way.distance)
        ? null
        : along;
  });
}
