part of 'plot_series.dart';

/// A polygon or polyline through a list of vertices, optionally closed and
/// filled. Vertices are [PlotPoint]s, so a polygon can follow parameters.
final class PolygonSeries extends ShapeSeries {
  /// Vertices in drawing order.
  final List<PlotPoint> vertices;

  /// Whether the last vertex joins back to the first.
  final bool closed;

  /// Whether the interior is filled (only meaningful when [closed]).
  final bool filled;

  /// Creates a polygon; throws [ArgumentError] for a non-finite fixed vertex. If
  /// any vertex evaluates to a non-finite number the polygon is undefined and
  /// draws nothing.
  PolygonSeries({
    required this.vertices,
    this.closed = true,
    this.filled = false,
    super.showLabel,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  }) {
    for (var i = 0; i < vertices.length; i++) {
      _requireFinitePoint(vertices[i], 'vertices[$i]');
    }
  }

  /// A regular polygon with [sides] vertices on a circle of [radius] around
  /// [center]. The first vertex sits at the angle [rotation], in radians,
  /// counter-clockwise from the positive x axis.
  ///
  /// The center, the radius and the rotation can be expressions, as in every
  /// other shape. Throws [ArgumentError] unless [sides] is at least 3 and a
  /// fixed [radius] is positive.
  factory PolygonSeries.regular({
    required PlotPoint center,
    required String radius,
    required int sides,
    String rotation = '0',
    bool filled = false,
    bool showLabel = false,
    SeriesStyle? style,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    String? label,
    YAxisSide yAxis = YAxisSide.left,
    bool showInLegend = true,
    Object? id,
    bool visible = true,
  }) {
    if (sides < 3) {
      throw ArgumentError.value(sides, 'sides', 'must be at least 3');
    }
    _requireFinitePoint(center, 'center');
    _requireScalar(radius, 'radius', positive: true);
    _requireScalar(rotation, 'rotation');
    final middle = _fixed(center);
    final size = PlotPoint.literalOf(radius);
    final turn = PlotPoint.literalOf(rotation);
    PlotPoint vertex(int i) {
      final angle = 2 * pi * i / sides;
      if (middle != null && size != null && turn != null) {
        return PlotPoint.fromOffset(
          middle + ui.Offset.fromDirection(turn + angle, size),
        );
      }
      return PlotPoint(
        '(${center.x}) + ($radius) * cos(($rotation) + $angle)',
        '(${center.y}) + ($radius) * sin(($rotation) + $angle)',
      );
    }

    return PolygonSeries(
      vertices: [for (var i = 0; i < sides; i++) vertex(i)],
      filled: filled,
      style: style,
      color: color,
      lineWidth: lineWidth,
      dashPattern: dashPattern,
      showLabel: showLabel,
      label: label,
      yAxis: yAxis,
      showInLegend: showInLegend,
      id: id,
      visible: visible,
    );
  }

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  PolygonSeries copyWith({
    List<PlotPoint>? vertices,
    bool? closed,
    bool? filled,
    bool? showLabel,
    String? label,
    bool clearLabel = false,
    SeriesStyle? style,
    bool clearStyle = false,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide? yAxis,
    bool? showInLegend,
    Object? id,
    bool clearId = false,
    bool? visible,
  }) => PolygonSeries(
    vertices: vertices ?? this.vertices,
    closed: closed ?? this.closed,
    filled: filled ?? this.filled,
    showLabel: showLabel ?? this.showLabel,
    label: clearLabel ? null : (label ?? this.label),
    style: clearStyle ? null : (style ?? this.style),
    color: color,
    lineWidth: lineWidth,
    dashPattern: dashPattern,
    yAxis: yAxis ?? this.yAxis,
    showInLegend: showInLegend ?? this.showInLegend,
    id: clearId ? null : (id ?? this.id),
    visible: visible ?? this.visible,
  );

  @override
  PolygonSeries transformedBy(PlotTransform transform, {Object? id}) =>
      copyWith(
        vertices: [for (final p in vertices) p.transformedBy(transform)],
        id: id,
      );

  /// Equatable identity: vertices, closed and filled plus the shared base fields.
  @override
  List<Object?> get props => [vertices, closed, filled, ...baseProps];
}
