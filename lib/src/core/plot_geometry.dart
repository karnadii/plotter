import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'math/bezier_kernel.dart';
import 'math/geometry_intersection_kernel.dart' as kernel;
import 'math/geometry_intersection_kernel.dart' show PlotCircle, PlotLine;

export 'math/geometry_intersection_kernel.dart' show PlotCircle, PlotLine;

/// Geometry with a ruler and a compass: constructions, transformations and
/// measurements on plain [Offset]s, to feed the shape series with.
///
/// A [PlotLine] is a pair of points and a [PlotCircle] a center with a radius,
/// so the result of one construction goes straight into the next:
///
/// ```dart
/// final (a, b, c) = (Offset(0, 0), Offset(4, 0), Offset(1, 3));
/// // The perpendicular from C to AB, and where it meets AB.
/// final height = PlotGeometry.perpendicularLine((a, b), c);
/// final foot = PlotGeometry.intersectLines((a, b), height);
/// LineSeries(point1: .fromOffset(height.$1), point2: .fromOffset(height.$2));
/// ```
///
/// Angles are in radians, counter-clockwise. A construction that has no answer,
/// such as a circle through three points on one line, returns `null` or an
/// empty list. Conic sections are in [PlotConic].
abstract final class PlotGeometry {
  // Constructions.

  /// The point halfway between [a] and [b].
  static Offset midpoint(Offset a, Offset b) => (a + b) / 2;

  /// The line through [point] parallel to [line].
  static PlotLine parallelLine(PlotLine line, Offset point) =>
      (point, point + _direction(line));

  /// The line through [point] perpendicular to [line].
  static PlotLine perpendicularLine(PlotLine line, Offset point) =>
      (point, point + _quarterTurn(_direction(line)));

  /// The line of all points as far from [a] as from [b].
  static PlotLine perpendicularBisector(Offset a, Offset b) =>
      perpendicularLine((a, b), midpoint(a, b));

  /// The line through [vertex] that halves the angle between the directions to
  /// [point1] and [point2].
  static PlotLine angleBisector(Offset point1, Offset vertex, Offset point2) {
    final toFirst = _unit(point1 - vertex);
    final toSecond = _unit(point2 - vertex);
    final between = toFirst + toSecond;
    // The directions are opposite: half of a straight angle is a right one.
    return (
      vertex,
      vertex + (between.distance < 1e-12 ? _quarterTurn(toFirst) : between),
    );
  }

  /// The point of the infinite [line] closest to [point].
  static Offset projectOnLine(Offset point, PlotLine line) {
    final direction = _direction(line);
    return line.$1 +
        direction *
            (_dot(point - line.$1, direction) / _dot(direction, direction));
  }

  /// The circle through three points, or `null` when they lie on one line.
  static PlotCircle? circumcircle(Offset a, Offset b, Offset c) {
    final center = intersectLines(
      perpendicularBisector(a, b),
      perpendicularBisector(b, c),
    );
    return center == null
        ? null
        : (center: center, radius: distance(center, a));
  }

  /// The tangents of [circle] through [point], each from [point] to where it
  /// touches: two from outside, one from the circle itself, none from inside.
  static List<PlotLine> tangents(PlotCircle circle, Offset point) {
    final (:center, :radius) = circle;
    final apart = distance(point, center);
    if ((apart - radius).abs() <= 1e-12 * radius) {
      return [perpendicularLine((center, point), point)];
    }
    if (!(apart > radius)) return const [];
    return [
      for (final touch in intersectCircles(circle, (
        center: midpoint(center, point),
        radius: apart / 2,
      )))
        (point, touch),
    ];
  }

  // Intersections.

  /// Where the infinite lines [line1] and [line2] cross; `null` when they are
  /// parallel.
  static Offset? intersectLines(PlotLine line1, PlotLine line2) =>
      kernel.intersectLines(line1, line2);

  /// Where the infinite [line] meets [circle]: no, one (tangent) or two points,
  /// from left to right.
  static List<Offset> intersectLineCircle(PlotLine line, PlotCircle circle) =>
      kernel.intersectLineCircle(line, circle);

  /// Where two circles meet: no, one (tangent) or two points, from left to
  /// right.
  static List<Offset> intersectCircles(
    PlotCircle circle1,
    PlotCircle circle2,
  ) => kernel.intersectCircles(circle1, circle2);

  /// The control points for a `BezierSeries` that follows [drawn], a line drawn
  /// by hand, without its wobbles.
  ///
  /// The curve passes within about [tolerance] of every point that was drawn, and
  /// keeps the corners. A larger tolerance gives a smoother curve with fewer
  /// points. Fewer than two different points give an empty list.
  ///
  /// The points can be positions on the canvas, so that the tolerance is in
  /// pixels: a few are enough for a finger or a mouse. Turn the result into data
  /// coordinates afterwards.
  ///
  /// ```dart sketch
  /// final points = PlotGeometry.smoothCurve(drawnOnCanvas, tolerance: 4);
  /// BezierSeries(
  ///   points: [
  ///     for (final p in points) .fromOffset(controller.canvasToWorld(p)),
  ///   ],
  /// );
  /// ```
  static List<Offset> smoothCurve(
    List<Offset> drawn, {
    required double tolerance,
  }) {
    if (!(tolerance > 0)) {
      throw ArgumentError.value(tolerance, 'tolerance', 'must be positive');
    }
    return fitBezier(drawn, tolerance);
  }

  // Transformations of one point. For a shape, transform its points.

  /// The mirror image of [point] in the infinite [line].
  static Offset reflectInLine(Offset point, PlotLine line) =>
      projectOnLine(point, line) * 2 - point;

  /// The mirror image of [point] in [center].
  static Offset reflectInPoint(Offset point, Offset center) =>
      center * 2 - point;

  /// [point] turned counter-clockwise by [angle] radians around [center].
  static Offset rotate(
    Offset point,
    double angle, {
    Offset center = Offset.zero,
  }) {
    final way = point - center;
    final cosine = math.cos(angle);
    final sine = math.sin(angle);
    return center +
        Offset(
          way.dx * cosine - way.dy * sine,
          way.dx * sine + way.dy * cosine,
        );
  }

  /// [point] moved so that it is [factor] times as far from [center].
  static Offset dilate(
    Offset point,
    double factor, {
    Offset center = Offset.zero,
  }) => center + (point - center) * factor;

  /// The inverse of [point] in [circle]: on the same ray from the center, with
  /// the product of the two distances equal to the radius squared.
  ///
  /// The center has no inverse, so it gives `null`.
  static Offset? invert(Offset point, PlotCircle circle) {
    final way = point - circle.center;
    if (way == Offset.zero) return null;
    return circle.center +
        way * (circle.radius * circle.radius / way.distanceSquared);
  }

  // Measurements.

  /// The distance between [a] and [b].
  static double distance(Offset a, Offset b) => (b - a).distance;

  /// The rise over run of [line]; infinite when it is vertical.
  static double slope(PlotLine line) {
    final direction = _direction(line);
    return direction.dx == 0 ? double.infinity : direction.dy / direction.dx;
  }

  /// The angle at [vertex] between the directions to [point1] and [point2],
  /// from 0 to pi.
  static double angle(Offset point1, Offset vertex, Offset point2) {
    final a = point1 - vertex;
    final b = point2 - vertex;
    return math.atan2(_cross(a, b).abs(), _dot(a, b));
  }

  /// The area inside the simple polygon with these [vertices].
  static double polygonArea(List<Offset> vertices) {
    var twice = 0.0;
    for (final (i, vertex) in vertices.indexed) {
      final next = vertices[(i + 1) % vertices.length];
      // From the first vertex, so a polygon far from the origin keeps its
      // digits.
      twice += _cross(vertex - vertices.first, next - vertices.first);
    }
    return twice.abs() / 2;
  }

  /// The area inside [circle].
  static double circleArea(PlotCircle circle) =>
      math.pi * circle.radius * circle.radius;

  /// The point of [segment] closest to [point], its two ends included.
  static Offset projectOnSegment(Offset point, PlotLine segment) =>
      kernel.projectOnSegment(point, segment);

  /// The distance from [point] to [segment].
  static double distanceToSegment(Offset point, PlotLine segment) =>
      kernel.distanceToSegment(point, segment);

  // Checks. The tolerance is the sine of the angle that still counts as none.

  /// Whether [line1] and [line2] have the same direction.
  static bool areParallel(
    PlotLine line1,
    PlotLine line2, {
    double tolerance = 1e-9,
  }) =>
      _cross(_unit(_direction(line1)), _unit(_direction(line2))).abs() <=
      tolerance;

  /// Whether [line1] and [line2] are at right angles.
  static bool arePerpendicular(
    PlotLine line1,
    PlotLine line2, {
    double tolerance = 1e-9,
  }) =>
      _dot(_unit(_direction(line1)), _unit(_direction(line2))).abs() <=
      tolerance;

  /// Whether [a], [b] and [c] lie on one line.
  static bool areCollinear(
    Offset a,
    Offset b,
    Offset c, {
    double tolerance = 1e-9,
  }) => a == b || areParallel((a, b), (a, c), tolerance: tolerance);

  /// Whether [point] lies inside [polygon] or on its outline.
  static bool pointInPolygon(Offset point, List<Offset> polygon) =>
      kernel.pointInPolygon(point, polygon);

  static Offset _direction(PlotLine line) => line.$2 - line.$1;

  static Offset _quarterTurn(Offset v) => Offset(-v.dy, v.dx);

  static Offset _unit(Offset v) => v == Offset.zero ? v : v / v.distance;

  static double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

  static double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;
}
