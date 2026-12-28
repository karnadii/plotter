part of 'plot_series.dart';

/// Validation shared by every geometry series part file. A fixed coordinate or
/// scalar is checked when the series is built (so a typo fails loudly, in
/// release builds too); one that needs evaluating cannot be known yet, so it is
/// checked when sampled, and an undefined figure simply draws nothing.
void _requireFinitePoint(PlotPoint value, String name) {
  final x = value.xLiteral;
  final y = value.yLiteral;
  if (x != null) requireFinite(x, '$name.x');
  if (y != null) requireFinite(y, '$name.y');
}

/// A scalar expression ([name] is a radius or an angle) must be non-blank, and
/// finite when it is a plain number; [positive] additionally rejects `<= 0`.
void _requireScalar(String value, String name, {bool positive = false}) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  final number = PlotPoint.literalOf(value);
  if (number == null) return;
  requireFinite(number, name);
  if (positive && number <= 0) {
    throw ArgumentError.value(value, name, 'must be positive');
  }
}

/// The literal offset of [point] when it is fixed, else `null`.
Offset? _fixed(PlotPoint point) => point.literalOffset;

/// A finite straight segment between two points.
///
/// Unlike `DataSeries.segment` (which samples two points into a polyline),
/// this series keeps the endpoints analytically: the renderer draws one exact
/// stroke and `snapTo` projects onto the true segment. The endpoints are
/// [PlotPoint]s, so a segment can follow parameters:
/// `SegmentSeries(start: PlotPoint('a', 'b'), end: const PlotPoint.at(3, 1))`.
final class SegmentSeries extends ShapeSeries {
  /// Start point.
  final PlotPoint start;

  /// End point.
  final PlotPoint end;

  /// Whether a right triangle below the line shows its slope: the way to the
  /// right and the way up from [start] to [end], each with its length.
  final bool showSlope;

  /// Creates a segment; throws [ArgumentError] when a fixed endpoint is
  /// non-finite. A zero-length (degenerate) segment is accepted and simply
  /// renders nothing, as is one whose endpoints do not evaluate to numbers.
  SegmentSeries({
    required this.start,
    required this.end,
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
    _requireFinitePoint(start, 'start');
    _requireFinitePoint(end, 'end');
  }

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  SegmentSeries copyWith({
    PlotPoint? start,
    PlotPoint? end,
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
  }) => SegmentSeries(
    start: start ?? this.start,
    end: end ?? this.end,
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
  SegmentSeries transformedBy(PlotTransform transform, {Object? id}) =>
      copyWith(
        start: start.transformedBy(transform),
        end: end.transformedBy(transform),
        id: id,
      );

  /// Equatable identity: endpoints plus the shared base fields.
  @override
  List<Object?> get props => [start, end, showSlope, ...baseProps];
}
