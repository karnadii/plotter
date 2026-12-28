import '../../config/viewport_spec.dart';
import '../../series/plot_series.dart';

/// Whether [series] looks wrong with different units on the two axes: a circle
/// becomes an ellipse, and an angle another angle.
bool hasShape(PlotSeries series) => switch (series) {
  CircleSeries() ||
  EllipseSeries() ||
  ConicSeries() ||
  ArcSeries() ||
  AngleSeries() ||
  RectangleSeries() ||
  PolygonSeries() ||
  BezierSeries() ||
  ParametricSeries() ||
  PolarSeries() ||
  ImplicitSeries() ||
  ComplexPointSeries() ||
  VectorSeries() ||
  VectorFieldSeries() ||
  SlopeFieldSeries() ||
  ImageSeries() => true,
  _ => false,
};

/// Whether [series] shows measured data, whose two axes have nothing to do with
/// each other.
bool isChart(PlotSeries series) => switch (series) {
  DataSeries() ||
  BarChartSeries() ||
  BoxPlotSeries() ||
  HistogramSeries() ||
  FrequencyPolygonSeries() ||
  DotPlotSeries() ||
  RegressionSeries() ||
  TableSeries() => true,
  _ => false,
};

/// Whether [series] covers whatever view it gets, so that it cannot tell which
/// one to choose.
bool fillsView(PlotSeries series) => switch (series) {
  FunctionSeries(:final xMin, :final xMax) => xMin == null || xMax == null,
  RegionBetweenSeries(:final xMin, :final xMax) => xMin == null || xMax == null,
  ImplicitSeries() ||
  ContourSeries() ||
  HeatmapSeries() ||
  VectorFieldSeries() ||
  SlopeFieldSeries() ||
  LineSeries() ||
  RaySeries() => true,
  NumberLineSeries(:final min, :final max) => min == null || max == null,
  _ => false,
};

/// [viewport] as a plot of [series] uses it.
///
/// When it gives every bound there is nothing to fit, and only shapes ask for
/// equal units. Otherwise the fit decides about them too.
ViewportSpec settledViewport(
  ViewportSpec? viewport,
  Iterable<PlotSeries> series,
) => switch (viewport ?? const ViewportSpec()) {
  final v when v.isFitted || v.lockAspectRatio != null => v,
  final v => v.copyWith(
    lockAspectRatio: series.any((s) => s.visible && hasShape(s)),
  ),
};
