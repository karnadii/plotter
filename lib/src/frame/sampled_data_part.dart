part of 'plot_frame.dart';

/// Sampled data for a single-point series, in math coordinates.
final class SampledPointSeries extends SampledSeries {
  /// Wraps [source] as a single point at ([x], [y]) in math space.
  const SampledPointSeries(super.source, this.x, this.y);

  /// X coordinate of the point in math space.
  final double x;

  /// Y coordinate of the point in math space.
  final double y;

  @override
  List<Object?> get props => [source, x, y];
}

/// Sampled data for a multi-point data series, in math coordinates.
final class SampledDataSeries extends SampledSeries {
  /// Wraps [source] as a polyline through [data] in math space.
  const SampledDataSeries(super.source, this.data);

  /// Vertex positions in math space.
  final List<Offset> data;

  @override
  List<Object?> get props => [source, data];
}

/// One resolved column of a [SampledTableSeries].
final class SampledTableColumn extends Equatable {
  /// Creates a resolved column with [name] and one [values] entry per row.
  ///
  /// The optional presentation fields are copied from the source
  /// [TableColumn]; `null` means "inherit from the owning series".
  const SampledTableColumn(
    this.name,
    this.values, {
    this.showPoints,
    this.showLines,
    this.color,
  });

  /// Column name.
  final String name;

  /// Resolved numeric values, one per row.
  final List<double> values;

  /// Per-column marker override inherited from the source column.
  final bool? showPoints;

  /// Per-column line override inherited from the source column.
  final bool? showLines;

  /// Per-column color override inherited from the source column.
  final Color? color;

  @override
  List<Object?> get props => [name, values, showPoints, showLines, color];
}

/// Sampled data for a resolved table series.
final class SampledTableSeries extends SampledSeries {
  /// Resolved numeric columns (name plus one value per row).
  final List<SampledTableColumn> columns;

  /// Wraps [source] with its resolved columns.
  const SampledTableSeries(super.source, this.columns);

  @override
  List<Object?> get props => [source, columns];
}

/// Sampled data for a fitted regression curve.
final class SampledRegressionSeries extends SampledSeries {
  /// The fitted polyline across the observed x range.
  final List<Offset> fitted;

  /// Observed and predicted values for residual rendering.
  final List<({double x, double observed, double predicted})> samples;

  /// Wraps [source] with its fitted geometry.
  const SampledRegressionSeries(super.source, this.fitted, this.samples);

  @override
  List<Object?> get props => [source, fitted, samples];
}

/// Sampled data for complex points mapped to `(re, im)`.
final class SampledComplexPointSeries extends SampledSeries {
  /// Resolved complex positions.
  final List<Offset> points;

  /// Wraps [source] with its resolved positions.
  const SampledComplexPointSeries(super.source, this.points);

  @override
  List<Object?> get props => [source, points];
}

/// Sampled data for a bar-chart series (one bar per category).
final class SampledBarChartSeries extends SampledSeries {
  /// Per-category bar values, in plot order.
  final List<BarChartItem> bars;

  /// Wraps [source] with one [BarChartItem] per category in [bars].
  const SampledBarChartSeries(super.source, this.bars);

  @override
  List<Object?> get props => [source, bars];
}

/// Sampled data for a histogram series (pre-binned counts).
final class SampledHistogramSeries extends SampledSeries {
  /// Binned counts, ordered from lowest to highest bin edge.
  final List<HistogramItem> bins;

  /// Wraps [source] with the pre-binned counts in [bins].
  const SampledHistogramSeries(super.source, this.bins);

  @override
  List<Object?> get props => [source, bins];
}

/// Sampled data for a box-plot series (one box per category).
final class SampledBoxPlotSeries extends SampledSeries {
  /// Per-category box statistics, in plot order.
  final List<BoxPlotItem> boxes;

  /// Wraps [source] with one [BoxPlotItem] per category in [boxes].
  const SampledBoxPlotSeries(super.source, this.boxes);

  @override
  List<Object?> get props => [source, boxes];
}

/// Sampled data for a dot plot (precomputed stacked dots).
final class SampledDotPlotSeries extends SampledSeries {
  /// The dots to render.
  final List<DotPlotItem> dots;

  /// Wraps [source] with its stacked dots.
  const SampledDotPlotSeries(super.source, this.dots);

  @override
  List<Object?> get props => [source, dots];
}

/// Sampled data for a frequency-polygon series (pre-computed vertices).
///
/// The vertices require no expression evaluation, so the sampler passes
/// the source's [points] through unchanged — exactly like
/// [SampledHistogramSeries].
final class SampledFrequencyPolygonSeries extends SampledSeries {
  /// Polygon vertices, each a bin center plus its frequency.
  final List<FrequencyPolygonPoint> points;

  /// Wraps [source] with the pass-through vertices in [points].
  const SampledFrequencyPolygonSeries(super.source, this.points);

  @override
  List<Object?> get props => [source, points];
}

/// Sampled data for a number-line series with optional finite endpoints.
final class SampledNumberLineSeries extends SampledSeries {
  /// Lower bound in math space, or null for an unbounded lower end.
  final double? min;

  /// Whether [min] is included in the marked range.
  final bool minInclusive;

  /// Upper bound in math space, or null for an unbounded upper end.
  final double? max;

  /// Whether [max] is included in the marked range.
  final bool maxInclusive;

  /// Y coordinate in math space at which the number line is drawn.
  final double yLevel;

  /// Wraps [source] as a number line on Y=[yLevel] with optional [min] / [max] endpoints.
  const SampledNumberLineSeries(
    super.source, {
    required this.min,
    required this.minInclusive,
    required this.max,
    required this.maxInclusive,
    required this.yLevel,
  });

  @override
  List<Object?> get props => [
    source,
    min,
    minInclusive,
    max,
    maxInclusive,
    yLevel,
  ];
}

/// Sampled data for an image series with resolved world-space [center].
final class SampledImageSeries extends SampledSeries {
  /// Wraps [source] anchored at [center] in math space.
  const SampledImageSeries(
    super.source, {
    required this.center,
    this.isDefined = true,
  });

  /// Resolved image center in math coordinates.
  final Offset center;

  @override
  final bool isDefined;

  @override
  List<Object?> get props => [source, center, isDefined];
}

/// Sampled data for a positioned text annotation, in math coordinates.
final class SampledTextSeries extends SampledSeries {
  /// X coordinate of the text anchor in math space.
  final double x;

  /// Y coordinate of the text anchor in math space.
  final double y;

  /// Wraps [source] as text anchored at ([x], [y]) in math space.
  const SampledTextSeries(super.source, {required this.x, required this.y});

  @override
  List<Object?> get props => [source, x, y];
}

/// Typed cause tag for a [PlotFrame] that did not sample cleanly.
///
/// Surfaced on [PlotFrame.diagnostic] so consumers (route-on-cause
/// panels, structured bug reports) can inspect the failure without
/// parsing the [PlotSampleStatus] enum or the verbatim
/// [PlotFrameDiagnostic.message] string. The partial
/// frame path used to discard the typed cause; this enum survives
/// the aggregation boundary.
enum PlotFrameFailureCause {
  /// A series had no registered renderer (neither per-plot nor global) and
  /// was skipped. The message names the series runtime type.
  missingRenderer,

  /// A formula can't be read, or uses a name that has no value. The message
  /// names the formula and says what is wrong with it.
  expressionInvalid,

  /// Engine threw or returned an unrecoverable error during
  /// evaluation. The original exception (if any) is preserved
  /// verbatim on [PlotFrameDiagnostic.message].
  engineFault,

  /// The configured [PlotSampler] threw while sampling (a custom sampler's
  /// bug, a lost isolate, ...). The plot renders an empty frame and keeps
  /// running; [PlotFrameDiagnostic.error] and `stackTrace` carry the original
  /// failure. This is how a host learns about sampler exceptions: there is
  /// no separate callback.
  samplerThrew,

  /// `tMin`/`tMax` (parametric) or `thetaMin`/`thetaMax` (polar)
  /// produced a degenerate range: NaN, infinite, or `max <= min`.
  /// Source: the sampler's degenerate-range guard.
  rangeDegenerate,

  /// Async trajectory integration stopped early when the per-frame
  /// scalar-evaluation budget ran out (see `BatchSampling`
  /// `maxTrajectoryEvals`). The trajectory keeps its points so far — a
  /// partial curve, not a gap.
  trajectoryBudgetExhausted,

  /// Catch-all. Used when a sampler reports a failure that does not map onto
  /// a more specific entry above.
  unknown,
}
