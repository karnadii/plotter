part of 'plot_series.dart';

/// A half-infinite ray starting at [origin], clipped to the live viewport
/// when drawn. The points are [PlotPoint]s, so the ray can follow parameters.
final class RaySeries extends ShapeSeries {
  /// Start of the ray.
  final PlotPoint origin;

  /// Second point the ray passes through; must differ from [origin].
  final PlotPoint through;

  /// Creates a ray starting at [origin] and passing through [through].
  ///
  /// Throws [ArgumentError] for a non-finite fixed coordinate or identical
  /// fixed [origin] and [through].
  RaySeries({
    required this.origin,
    required this.through,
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
    _requireFinitePoint(origin, 'origin');
    _requireFinitePoint(through, 'through');
    final o = _fixed(origin);
    if (o != null && o == _fixed(through)) {
      throw ArgumentError.value(through, 'through', 'must differ from origin');
    }
  }

  /// Creates a ray starting at [origin] in the direction of [direction].
  ///
  /// Throws [ArgumentError] when [direction] is non-finite or zero.
  factory RaySeries.fromDirection({
    required PlotPoint origin,
    required Offset direction,
    bool showLabel = false,
    String? label,
    SeriesStyle? style,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide yAxis = YAxisSide.left,
    bool showInLegend = true,
    Object? id,
    bool visible = true,
  }) {
    if (!direction.isFinite || direction == Offset.zero) {
      throw ArgumentError.value(
        direction,
        'direction',
        'must be finite and not zero',
      );
    }
    final start = _fixed(origin);
    return RaySeries(
      origin: origin,
      through: start != null
          ? PlotPoint.fromOffset(start + direction)
          : PlotPoint(
              '(${origin.x}) + (${direction.dx})',
              '(${origin.y}) + (${direction.dy})',
            ),
      showLabel: showLabel,
      label: label,
      style: style,
      color: color,
      lineWidth: lineWidth,
      dashPattern: dashPattern,
      yAxis: yAxis,
      showInLegend: showInLegend,
      id: id,
      visible: visible,
    );
  }

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  RaySeries copyWith({
    PlotPoint? origin,
    PlotPoint? through,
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
  }) => RaySeries(
    origin: origin ?? this.origin,
    through: through ?? this.through,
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
  RaySeries transformedBy(PlotTransform transform, {Object? id}) => copyWith(
    origin: origin.transformedBy(transform),
    through: through.transformedBy(transform),
    id: id,
  );

  /// Equatable identity: the two points plus the shared base fields.
  @override
  List<Object?> get props => [origin, through, ...baseProps];
}
