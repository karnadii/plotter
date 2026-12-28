part of 'plot_frame.dart';

/// Sampled [SegmentSeries]: exact endpoints passed through in math space.
final class SampledSegmentSeries extends SampledSeries {
  /// Wraps [source] with its [start] / [end] endpoints.
  const SampledSegmentSeries(super.source, this.start, this.end);

  /// First endpoint in math space.
  final Offset start;

  /// Second endpoint in math space.
  final Offset end;

  @override
  bool get isDefined => start.isFinite && end.isFinite;

  @override
  List<Object?> get props => [source, start, end];
}

/// Sampled [LineSeries]: two defining points passed through in math space.
final class SampledLineSeries extends SampledSeries {
  /// Wraps [source] with its two defining points.
  const SampledLineSeries(super.source, this.point1, this.point2);

  /// First point on the line in math space.
  final Offset point1;

  /// Second point on the line in math space.
  final Offset point2;

  @override
  bool get isDefined => point1.isFinite && point2.isFinite && point1 != point2;

  @override
  List<Object?> get props => [source, point1, point2];
}

/// Sampled [RaySeries]: origin and direction passed through in math space.
final class SampledRaySeries extends SampledSeries {
  /// Wraps [source] with its [origin] / [direction].
  const SampledRaySeries(super.source, this.origin, this.direction);

  /// Start of the ray in math space.
  final Offset origin;

  /// Direction of the ray in math space.
  final Offset direction;

  @override
  bool get isDefined =>
      origin.isFinite && direction.isFinite && direction.distanceSquared > 0;

  @override
  List<Object?> get props => [source, origin, direction];
}

/// Sampled [CircleSeries]: center, radius and fill flag passed through.
final class SampledCircleSeries extends SampledSeries {
  /// Wraps [source] with its analytic circle geometry.
  const SampledCircleSeries(super.source, this.center, this.radius);

  /// Center in math space.
  final Offset center;

  /// Radius in math units.
  final double radius;

  @override
  bool get isDefined => center.isFinite && radius.isFinite && radius > 0;

  @override
  List<Object?> get props => [source, center, radius];
}

/// Sampled [EllipseSeries]: its center, radii and turn as numbers.
final class SampledEllipseSeries extends SampledSeries {
  /// Wraps [source] with its analytic ellipse geometry.
  const SampledEllipseSeries(
    super.source,
    this.center,
    this.radiusX,
    this.radiusY, {
    this.rotation = 0,
  });

  /// Center in math space.
  final Offset center;

  /// Horizontal radius in math units.
  final double radiusX;

  /// Vertical radius in math units.
  final double radiusY;

  /// Counter-clockwise turn around the center in radians.
  final double rotation;

  @override
  bool get isDefined =>
      center.isFinite &&
      radiusX.isFinite &&
      radiusX > 0 &&
      radiusY.isFinite &&
      radiusY > 0 &&
      rotation.isFinite;

  @override
  List<Object?> get props => [source, center, radiusX, radiusY, rotation];
}

/// Sampled [RectangleSeries]: its center, sides and turn as numbers.
final class SampledRectangleSeries extends SampledSeries {
  /// Wraps [source] with its analytic rectangle geometry.
  const SampledRectangleSeries(
    super.source,
    this.center,
    this.width,
    this.height, {
    this.rotation = 0,
  });

  /// Center in math space.
  final Offset center;

  /// Full width in math units.
  final double width;

  /// Full height in math units.
  final double height;

  /// Counter-clockwise turn around the center in radians.
  final double rotation;

  /// The four corners, counter-clockwise.
  List<Offset> get corners => [
    for (final (x, y) in const [
      (-0.5, -0.5),
      (0.5, -0.5),
      (0.5, 0.5),
      (-0.5, 0.5),
    ])
      PlotGeometry.rotate(
        center + Offset(x * width, y * height),
        rotation,
        center: center,
      ),
  ];

  @override
  bool get isDefined =>
      center.isFinite &&
      width.isFinite &&
      width > 0 &&
      height.isFinite &&
      height > 0 &&
      rotation.isFinite;

  @override
  List<Object?> get props => [source, center, width, height, rotation];
}

/// Sampled [ArcSeries]: center, radius and angles passed through.
final class SampledArcSeries extends SampledSeries {
  /// Wraps [source] with its analytic arc geometry.
  const SampledArcSeries(
    super.source,
    this.center,
    this.radius,
    this.startAngle,
    this.endAngle,
  );

  /// Center of the underlying circle in math space.
  final Offset center;

  /// Radius in math units.
  final double radius;

  /// Start angle in radians.
  final double startAngle;

  /// End angle in radians.
  final double endAngle;

  @override
  bool get isDefined =>
      center.isFinite &&
      radius.isFinite &&
      radius > 0 &&
      startAngle.isFinite &&
      endAngle.isFinite;

  @override
  List<Object?> get props => [source, center, radius, startAngle, endAngle];
}

/// Sampled [PolygonSeries]: its vertices as numbers.
final class SampledPolygonSeries extends SampledSeries {
  /// Wraps [source] with its [vertices].
  const SampledPolygonSeries(super.source, this.vertices);

  /// Polygon vertices in math space.
  final List<Offset> vertices;

  @override
  bool get isDefined => vertices.every((v) => v.isFinite);

  @override
  List<Object?> get props => [source, vertices];
}

/// Sampled [BezierSeries]: its control points as numbers.
final class SampledBezierSeries extends SampledSeries {
  /// Wraps [source] with its control [points].
  const SampledBezierSeries(super.source, this.points, this.degree);

  /// The control points of all pieces in math space.
  final List<Offset> points;

  /// The degree of every piece.
  final int degree;

  @override
  bool get isDefined => points.every((p) => p.isFinite);

  @override
  List<Object?> get props => [source, points, degree];
}

/// Sampled [AngleSeries]: ray endpoints, arc radius and arm flag passed through.
final class SampledAngleSeries extends SampledSeries {
  /// Wraps [source] with its angle construction geometry.
  const SampledAngleSeries(
    super.source,
    this.point1,
    this.vertex,
    this.point2,
    this.radius,
  );

  /// First arm endpoint in math space.
  final Offset point1;

  /// Vertex in math space.
  final Offset vertex;

  /// Second arm endpoint in math space.
  final Offset point2;

  /// Arc radius in math units.
  final double radius;

  @override
  bool get isDefined =>
      point1.isFinite &&
      vertex.isFinite &&
      point2.isFinite &&
      radius.isFinite &&
      radius > 0 &&
      point1 != vertex &&
      point2 != vertex;

  @override
  List<Object?> get props => [source, point1, vertex, point2, radius];
}

/// Sampled [ConicSeries]: its six coefficients as numbers.
final class SampledConicSeries extends SampledSeries {
  /// Wraps [source] with its resolved [conic].
  const SampledConicSeries(super.source, this.conic);

  /// The conic to draw.
  final PlotConic conic;

  @override
  bool get isDefined => [
    conic.a,
    conic.b,
    conic.c,
    conic.d,
    conic.e,
    conic.f,
  ].every((coefficient) => coefficient.isFinite);

  @override
  List<Object?> get props => [source, conic];
}
