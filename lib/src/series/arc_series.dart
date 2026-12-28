part of 'plot_series.dart';

/// A circular arc, swept counter-clockwise from [startAngle] to [endAngle]
/// (radians, measured from the positive X axis).
///
/// A negative sweep (`endAngle < startAngle`) draws clockwise. The centre is a
/// [PlotPoint] and the radius and angles are expressions (`'pi/2'`), so the arc
/// can follow parameters. A [filled] arc is a sector, like a slice of a pie.
final class ArcSeries extends ShapeSeries {
  /// Centre of the underlying circle.
  final PlotPoint center;

  /// Radius in data units; must be strictly positive.
  final String radius;

  /// Start angle in radians, as an expression.
  final String startAngle;

  /// End angle in radians; the sweep is `endAngle - startAngle`.
  final String endAngle;

  /// Whether the sector between the arc and [center] is filled, with its two
  /// straight sides drawn.
  final bool filled;

  /// Creates an arc; throws [ArgumentError] for non-finite fixed values or a
  /// fixed radius that is not positive. An empty sweep is accepted and paints
  /// nothing. Expressions are checked when sampled; an undefined arc paints
  /// nothing.
  ArcSeries({
    required this.center,
    required this.radius,
    required this.startAngle,
    required this.endAngle,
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
    _requireFinitePoint(center, 'center');
    _requireScalar(radius, 'radius', positive: true);
    _requireScalar(startAngle, 'startAngle');
    _requireScalar(endAngle, 'endAngle');
  }

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  ArcSeries copyWith({
    PlotPoint? center,
    String? radius,
    String? startAngle,
    String? endAngle,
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
  }) => ArcSeries(
    center: center ?? this.center,
    radius: radius ?? this.radius,
    startAngle: startAngle ?? this.startAngle,
    endAngle: endAngle ?? this.endAngle,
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
  ArcSeries transformedBy(PlotTransform transform, {Object? id}) => copyWith(
    center: center.transformedBy(transform),
    radius: _scaled(radius, transform),
    startAngle: _turned(startAngle, transform),
    endAngle: _turned(endAngle, transform),
    id: id,
  );

  /// Equatable identity: every field of the arc plus the shared base fields.
  @override
  List<Object?> get props => [
    center,
    radius,
    startAngle,
    endAngle,
    filled,
    ...baseProps,
  ];
}
