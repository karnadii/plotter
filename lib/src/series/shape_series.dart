part of 'plot_series.dart';

/// [length] after [transform].
String _scaled(String length, PlotTransform transform) =>
    PlotPoint.weightedSum([(transform.scale, length)]);

/// The direction [angle] after [transform].
String _turned(String angle, PlotTransform transform) => PlotPoint.weightedSum([
  (transform.mirrors ? -1 : 1, angle),
], transform.angle);

/// The base of the geometric shapes: [SegmentSeries], [LineSeries],
/// [RaySeries], [CircleSeries], [EllipseSeries], [RectangleSeries],
/// [ArcSeries], [PolygonSeries], [BezierSeries], [AngleSeries] and
/// [ConicSeries].
abstract class ShapeSeries extends PlotSeries {
  /// Creates a shape; see [PlotSeries] for the shared arguments.
  ShapeSeries({
    this.showLabel = false,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  });

  /// Whether [label] is also written next to the shape, in its color.
  final bool showLabel;

  @override
  List<Object?> get baseProps => [...super.baseProps, showLabel];
}
