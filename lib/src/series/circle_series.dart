part of 'plot_series.dart';

/// A circle (or filled disc) with an analytic outline.
///
/// The centre is a [PlotPoint] and the radius an expression, so the circle can
/// follow parameters: `CircleSeries(center: PlotPoint('a', 'b'), radius: 'r')`.
final class CircleSeries extends ShapeSeries {
  /// Centre in data coordinates.
  final PlotPoint center;

  /// Radius in data units, as an expression (`'2'`, `'r'`). Must be
  /// strictly positive; a non-positive or non-finite value leaves the circle
  /// undefined, and it draws nothing.
  final String radius;

  /// Whether the disc is filled.
  final bool filled;

  /// Creates a circle; throws [ArgumentError] for a non-finite fixed centre or a
  /// fixed radius that is not strictly positive. A radius that evaluates to a
  /// non-positive or non-finite number leaves the circle undefined (nothing is
  /// drawn).
  CircleSeries({
    required this.center,
    required this.radius,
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
  }

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  CircleSeries copyWith({
    PlotPoint? center,
    String? radius,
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
  }) => CircleSeries(
    center: center ?? this.center,
    radius: radius ?? this.radius,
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
  CircleSeries transformedBy(PlotTransform transform, {Object? id}) => copyWith(
    center: center.transformedBy(transform),
    radius: _scaled(radius, transform),
    id: id,
  );

  /// Equatable identity: centre, radius and fill plus the shared base fields.
  @override
  List<Object?> get props => [center, radius, filled, ...baseProps];
}
