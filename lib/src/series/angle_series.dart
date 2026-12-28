part of 'plot_series.dart';

/// An angle marker at [vertex], measured from the arm toward [point1] to the
/// arm toward [point2], with an arc of the given radius and optional arms.
/// A right angle gets a small square in place of the arc.
///
/// Points are [PlotPoint]s and the radius an expression, so the marker can
/// follow parameters.
final class AngleSeries extends ShapeSeries {
  /// A point on the first arm; must differ from [vertex].
  final PlotPoint point1;

  /// The vertex.
  final PlotPoint vertex;

  /// A point on the second arm; must differ from [vertex].
  final PlotPoint point2;

  /// Marker arc radius in data units, as an expression; must be strictly
  /// positive.
  final String radius;

  /// Whether the two arms are drawn.
  final bool showArms;

  /// The unit of the size written next to the arc, as in `45°` or `0.79 rad`, or
  /// null for no size.
  final AngleUnit? measure;

  /// Creates an angle; throws [ArgumentError] for non-finite fixed values, a fixed
  /// radius that is not positive, or a fixed arm point equal to the vertex. Values
  /// that only become degenerate once evaluated leave the marker undefined and it
  /// draws nothing.
  AngleSeries({
    required this.point1,
    required this.vertex,
    required this.point2,
    this.radius = '0.5',
    this.showArms = true,
    this.measure,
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
    _requireFinitePoint(point1, 'point1');
    _requireFinitePoint(vertex, 'vertex');
    _requireFinitePoint(point2, 'point2');
    _requireScalar(radius, 'radius', positive: true);
    final v = _fixed(vertex);
    if (v != null && v == _fixed(point1)) {
      throw ArgumentError.value(point1, 'point1', 'must differ from vertex');
    }
    if (v != null && v == _fixed(point2)) {
      throw ArgumentError.value(point2, 'point2', 'must differ from vertex');
    }
  }

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  AngleSeries copyWith({
    PlotPoint? point1,
    PlotPoint? vertex,
    PlotPoint? point2,
    String? radius,
    bool? showArms,
    AngleUnit? measure,
    bool clearMeasure = false,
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
  }) => AngleSeries(
    point1: point1 ?? this.point1,
    vertex: vertex ?? this.vertex,
    point2: point2 ?? this.point2,
    radius: radius ?? this.radius,
    showArms: showArms ?? this.showArms,
    measure: clearMeasure ? null : (measure ?? this.measure),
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
  AngleSeries transformedBy(PlotTransform transform, {Object? id}) => copyWith(
    point1: point1.transformedBy(transform),
    vertex: vertex.transformedBy(transform),
    point2: point2.transformedBy(transform),
    radius: _scaled(radius, transform),
    id: id,
  );

  /// Equatable identity: every field of the angle plus the shared base fields.
  @override
  List<Object?> get props => [
    point1,
    vertex,
    point2,
    radius,
    showArms,
    measure,
    ...baseProps,
  ];
}
