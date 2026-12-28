// Analytical geometry intersection kernel.
//
// Pure, allocation-light 2D geometry over `dart:ui` [Offset] values. Every
// routine is fail-soft: non-finite (NaN / Infinity) inputs, degenerate
// segments, coincident circles and zero-length directions never throw and
// instead return a well-defined empty / fallback result. All predicates use
// a `1e-12` relative tolerance so the same code behaves at magnitudes from
// `1e-12` (microscopic constructions) up to `1e12` (astronomical viewports).

import 'dart:math' as math;
import 'dart:ui';

/// Relative tolerance used by every predicate in this kernel.
const double _kEpsilon = 1e-12;

/// Returns a scale-aware absolute tolerance for a characteristic magnitude
/// [scale]. The floor keeps the tolerance non-zero for fully degenerate input
/// without making it large enough to swallow meaningful microscopic geometry.
double _tolerance(double scale) {
  final s = scale.abs();
  if (!s.isFinite || s == 0) return 1e-300;
  return _kEpsilon * s;
}

/// Whether an [Offset] has two finite coordinates.
bool _isFinite(Offset o) => o.dx.isFinite && o.dy.isFinite;

/// Cross product (2D determinant) of [u] and [v].
double _cross(Offset u, Offset v) => u.dx * v.dy - u.dy * v.dx;

/// Dot product of [u] and [v].
double _dot(Offset u, Offset v) => u.dx * v.dx + u.dy * v.dy;

/// Sorts [points] in place by x, then by y (ascending).
void _sortByDxThenDy(List<Offset> points) {
  points.sort((a, b) {
    final byX = a.dx.compareTo(b.dx);
    return byX != 0 ? byX : a.dy.compareTo(b.dy);
  });
}

/// A straight line through two different points, or the segment between them.
typedef PlotLine = (Offset, Offset);

/// A circle in data coordinates.
typedef PlotCircle = ({Offset center, double radius});

/// Intersection of the infinite lines through [line1] and [line2].
///
/// Returns the single point where the lines cross, or `null` when the lines
/// are parallel, coincident, degenerate, or any coordinate is non-finite.
/// The parallel test is scale-relative (the sine of the angle between the
/// direction vectors must exceed `1e-12`), so it works unchanged from
/// microscopic to astronomical magnitudes.
Offset? intersectLines(PlotLine line1, PlotLine line2) {
  final (p1, p2) = line1;
  final (p3, p4) = line2;
  if (!_isFinite(p1) || !_isFinite(p2) || !_isFinite(p3) || !_isFinite(p4)) {
    return null;
  }
  final d1 = p2 - p1;
  final d2 = p4 - p3;
  final len1 = math.sqrt(_dot(d1, d1));
  final len2 = math.sqrt(_dot(d2, d2));
  if (!len1.isFinite || !len2.isFinite || len1 == 0 || len2 == 0) {
    return null;
  }
  final denom = _cross(d1, d2);
  if (!denom.isFinite || denom.abs() <= _tolerance(len1 * len2)) {
    return null;
  }
  final t = _cross(p3 - p1, d2) / denom;
  if (!t.isFinite) return null;
  final result = p1 + d1 * t;
  return _isFinite(result) ? result : null;
}

/// Intersections of the infinite [line] with [circle].
///
/// Returns zero, one (tangent) or two points, sorted by x then y. Degenerate directions,
/// non-finite inputs and non-finite radii yield an empty list. The quadratic
/// is solved after normalising the line direction to a unit vector, which
/// keeps the perpendicular-distance comparison well conditioned.
List<Offset> intersectLineCircle(PlotLine line, PlotCircle circle) {
  final (a, b) = line;
  final (:center, :radius) = circle;
  if (!_isFinite(a) ||
      !_isFinite(b) ||
      !_isFinite(center) ||
      !radius.isFinite ||
      radius < 0) {
    return const <Offset>[];
  }
  final d = b - a;
  final len = math.sqrt(_dot(d, d));
  if (!len.isFinite || len == 0) return const <Offset>[];
  final u = d / len;
  final w = a - center;

  // Signed distance along the line to the point closest to the center.
  final along = -_dot(w, u);
  final closest = a + u * along;
  final perpOffset = w + u * along; // vector from center to `closest`
  final perp = math.sqrt(_dot(perpOffset, perpOffset));

  final tol = _tolerance(math.max(radius, math.max(len, perp)));
  if (perp > radius + tol) return const <Offset>[];

  if ((perp - radius).abs() <= tol) {
    return <Offset>[closest];
  }
  final halfChord = math.sqrt(math.max(0.0, radius * radius - perp * perp));
  final p1 = closest + u * halfChord;
  final p2 = closest - u * halfChord;
  final result = <Offset>[p1, p2];
  _sortByDxThenDy(result);
  return result;
}

/// Intersections of two circles.
///
/// Returns zero, one (tangent) or two points, sorted by x then y. Coincident centers, contained circles, disjoint circles and non-finite
/// inputs yield an empty list rather than throwing.
List<Offset> intersectCircles(PlotCircle circle1, PlotCircle circle2) {
  final (center: c1, radius: r1) = circle1;
  final (center: c2, radius: r2) = circle2;
  if (!_isFinite(c1) ||
      !_isFinite(c2) ||
      !r1.isFinite ||
      !r2.isFinite ||
      r1 < 0 ||
      r2 < 0) {
    return const <Offset>[];
  }
  final d = c2 - c1;
  final dist = math.sqrt(_dot(d, d));
  final tol = _tolerance(math.max(dist, math.max(r1, r2)));

  if (!dist.isFinite || dist <= tol) {
    // Coincident centers: either no single solution (equal radii → infinitely
    // many) or one strictly inside the other. Both are represented as empty.
    return const <Offset>[];
  }
  if (dist > r1 + r2 + tol) return const <Offset>[]; // externally disjoint
  if (dist < (r1 - r2).abs() - tol) return const <Offset>[]; // containment

  final unit = d / dist;
  final a = (r1 * r1 - r2 * r2 + dist * dist) / (2 * dist);
  final hSquared = math.max(0.0, r1 * r1 - a * a);
  final base = c1 + unit * a;

  // External / internal tangency collapses the two roots to one point.
  if (hSquared <= tol * tol) return <Offset>[base];

  final h = math.sqrt(hSquared);
  final normal = Offset(-unit.dy, unit.dx);
  final result = <Offset>[base + normal * h, base - normal * h];
  _sortByDxThenDy(result);
  return result;
}

/// Closest point to [p] on [segment], its two ends included.
///
/// A segment without length returns its start. Non-finite coordinates are
/// fail-soft: an invalid start yields [Offset.zero], while an invalid [p] or
/// end returns the start.
Offset projectOnSegment(Offset p, PlotLine segment) {
  final (a, b) = segment;
  if (!_isFinite(a)) return Offset.zero;
  if (!_isFinite(p) || !_isFinite(b)) return a;
  final ab = b - a;
  final denom = _dot(ab, ab);
  if (!denom.isFinite || denom == 0) return a;
  var t = _dot(p - a, ab) / denom;
  if (!t.isFinite) return a;
  if (t < 0) {
    t = 0;
  } else if (t > 1) {
    t = 1;
  }
  final result = a + ab * t;
  return _isFinite(result) ? result : a;
}

/// Shortest Euclidean distance from [p] to [segment].
///
/// Computed from [projectOnSegment], so a point inside the segment's span
/// gets its perpendicular distance and a point beyond an endpoint gets the
/// distance to that endpoint. Non-finite inputs return `0.0` (fail-soft).
double distanceToSegment(Offset p, PlotLine segment) {
  final (a, b) = segment;
  if (!_isFinite(p) || !_isFinite(a) || !_isFinite(b)) return 0.0;
  final d = p - projectOnSegment(p, segment);
  final result = math.sqrt(_dot(d, d));
  return result.isFinite ? result : 0.0;
}

/// Whether [p] lies inside the simple polygon [polygon] (ray casting).
///
/// Uses the even-odd crossing rule and is boundary-tolerant: a point lying on
/// any polygon edge within a `1e-12` relative tolerance counts as inside.
/// Non-finite points, polygons with fewer than three vertices, and polygons
/// containing a non-finite vertex return `false` (fail-soft).
bool pointInPolygon(Offset p, List<Offset> polygon) {
  if (!_isFinite(p) || polygon.length < 3) return false;
  for (final vertex in polygon) {
    if (!_isFinite(vertex)) return false;
  }

  var scale = p.dx.abs();
  scale = math.max(scale, p.dy.abs());
  for (final vertex in polygon) {
    scale = math.max(scale, vertex.dx.abs());
    scale = math.max(scale, vertex.dy.abs());
  }
  final tol = _tolerance(scale);

  var inside = false;
  var j = polygon.length - 1;
  for (var i = 0; i < polygon.length; j = i++) {
    final vi = polygon[i];
    final vj = polygon[j];
    final edge = vj - vi;
    final ap = p - vi;
    final len = math.sqrt(_dot(edge, edge));

    // Boundary tolerance: perpendicular distance to the (possibly degenerate)
    // edge plus an axis-aligned span check.
    if (len == 0) {
      if ((ap.dx).abs() <= tol && (ap.dy).abs() <= tol) return true;
    } else {
      final perpDistance = _cross(edge, ap) / len;
      if (perpDistance.abs() <= tol &&
          p.dx >= math.min(vi.dx, vj.dx) - tol &&
          p.dx <= math.max(vi.dx, vj.dx) + tol &&
          p.dy >= math.min(vi.dy, vj.dy) - tol &&
          p.dy <= math.max(vi.dy, vj.dy) + tol) {
        return true;
      }
    }

    // Standard crossing test with a half-open y interval avoids double-counting
    // vertices that lie exactly on the cast ray.
    if ((vi.dy > p.dy) != (vj.dy > p.dy)) {
      final xCross = vi.dx + (p.dy - vi.dy) * (vj.dx - vi.dx) / (vj.dy - vi.dy);
      if (p.dx < xCross) inside = !inside;
    }
  }
  return inside;
}
