part of 'plot_series.dart';

/// A single vertex of a [FrequencyPolygonSeries].
///
/// The [x] coordinate is the bin center and [y] is the bin's frequency
/// (or count/density). A polygon is the ordered sequence of these
/// vertices; no bin edges are stored because the renderer connects
/// centers directly.
final class FrequencyPolygonPoint extends Equatable {
  /// The bin center (math-space x coordinate).
  final double x;

  /// The frequency at this bin (math-space y coordinate).
  final double y;

  /// Creates a vertex. This `const` form is intended for literals;
  /// use [FrequencyPolygonPoint.checked] when inputs come from an
  /// untrusted or dynamic source so validation survives `--release`
  /// (Dart `assert`s are stripped in release builds).
  const FrequencyPolygonPoint({required this.x, required this.y});

  /// Creates a vertex after validating that [x] and [y] are finite.
  factory FrequencyPolygonPoint.checked({
    required double x,
    required double y,
  }) {
    _validateFrequencyPolygonPoint(x: x, y: y);
    return FrequencyPolygonPoint(x: x, y: y);
  }

  /// Equatable identity: both coordinates participate in `==` and
  /// `hashCode`.
  @override
  List<Object?> get props => [x, y];
}

/// Throws [ArgumentError] when either coordinate is NaN or infinite.
///
/// Kept as a top-level helper (like `_validateHistogramItem`) so both
/// the point's `checked` factory and the series constructor share one
/// release-safe validation path.
void _validateFrequencyPolygonPoint({required double x, required double y}) {
  requireFinite(x, 'x');
  requireFinite(y, 'y');
}

/// A [PlotSeries] that draws a frequency polygon through pre-computed
/// bin centers and frequencies.
///
/// By default the first and last vertices are connected down to a
/// [baseline] (y = 0), which is the conventional way to close a
/// frequency polygon so the area reads as a distribution. Set
/// [closeAtBaseline] to `false` to draw only the open polyline.
///
/// The model is deliberately lenient about geometry: vertices need not
/// be sorted and repeated x values are allowed (they overdraw in paint
/// order). Strictness lives at the construction boundary — both the
/// [FrequencyPolygonPoint.checked] factory and this constructor throw
/// [ArgumentError] on non-finite values — while the renderer skips
/// non-finite / log-unrepresentable vertices instead of throwing.
final class FrequencyPolygonSeries extends PlotSeries {
  /// The ordered vertices to connect; each supplies a bin center and
  /// its frequency.
  final List<FrequencyPolygonPoint> points;

  /// Whether to connect the first and last vertices down to [baseline].
  ///
  /// Defaults to `true` (standard frequency polygon). When `false`, only
  /// the open polyline through [points] is drawn.
  final bool closeAtBaseline;

  /// The y value used by the closing segments.
  ///
  /// Defaults to `0.0`; must be finite. Ignored when
  /// [closeAtBaseline] is `false`, though it is still validated at
  /// construction time to keep the model internally consistent.
  final double baseline;

  /// Creates a frequency polygon and validates every vertex plus the
  /// [baseline]. Throws [ArgumentError] on non-finite inputs.
  FrequencyPolygonSeries({
    required this.points,
    this.closeAtBaseline = true,
    this.baseline = 0.0,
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
    requireFinite(baseline, 'baseline');
    for (final point in points) {
      _validateFrequencyPolygonPoint(x: point.x, y: point.y);
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates every vertex and [baseline].
  FrequencyPolygonSeries copyWith({
    List<FrequencyPolygonPoint>? points,
    bool? closeAtBaseline,
    double? baseline,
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
  }) => FrequencyPolygonSeries(
    points: points ?? this.points,
    closeAtBaseline: closeAtBaseline ?? this.closeAtBaseline,
    baseline: baseline ?? this.baseline,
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

  /// Equatable identity: vertices, closing flag, baseline, and the
  /// inherited [PlotSeries] fields.
  @override
  List<Object?> get props => [points, closeAtBaseline, baseline, ...baseProps];
}
