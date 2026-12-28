part of 'plot_series.dart';

/// An infinite straight line through two points, clipped to the live viewport
/// when drawn. The points are [PlotPoint]s, so the line can follow parameters.
final class LineSeries extends ShapeSeries {
  /// First point on the line.
  final PlotPoint point1;

  /// Second point on the line; must differ from [point1].
  final PlotPoint point2;

  /// Whether a right triangle below the line shows its slope: the way to the
  /// right and the way up from [point1] to [point2], each with its length.
  final bool showSlope;

  /// Creates a line; throws [ArgumentError] for a non-finite fixed point or two
  /// equal fixed points (no direction). Points that coincide only once evaluated
  /// leave the line undefined, and it draws nothing.
  LineSeries({
    required this.point1,
    required this.point2,
    this.showSlope = false,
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
    _requireFinitePoint(point2, 'point2');
    final a = _fixed(point1);
    if (a != null && a == _fixed(point2)) {
      throw ArgumentError.value(
        point2,
        'point2',
        'must differ from point1 to define a line direction',
      );
    }
  }

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  LineSeries copyWith({
    PlotPoint? point1,
    PlotPoint? point2,
    bool? showSlope,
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
  }) => LineSeries(
    point1: point1 ?? this.point1,
    point2: point2 ?? this.point2,
    showSlope: showSlope ?? this.showSlope,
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
  LineSeries transformedBy(PlotTransform transform, {Object? id}) => copyWith(
    point1: point1.transformedBy(transform),
    point2: point2.transformedBy(transform),
    id: id,
  );

  /// Equatable identity: the two points plus the shared base fields.
  @override
  List<Object?> get props => [point1, point2, showSlope, ...baseProps];
}
