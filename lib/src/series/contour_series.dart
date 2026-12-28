part of 'plot_series.dart';

/// A contour plot of an explicit function z = f(x, y).
///
/// ```dart
/// ContourSeries(expression: 'x^2 - y^2', filled: true, labeled: true)
/// ```

final class ContourSeries extends PlotSeries {
  /// Expression string for the explicit function `z = f(x, y)` whose level curves are drawn.
  final String expression;

  /// The `z` values to draw a line at, or null for about ten round values
  /// spread over the values in view.
  ///
  /// Set them to keep the lines at the same heights while the plot pans.
  final List<double>? levels;

  /// Optional per-level stroke colors. Indexed by `levels`
  /// position; the palette fallback (the series color, opacity-
  /// ramped across levels) is used when null or when the level
  /// index overflows the list. An empty list is normalized to null
  /// so banded fills cannot divide by `levelColors.length`.
  final List<Color>? levelColors;

  /// Whether to also fill the bands between the levels, below the lowest and
  /// above the highest one.
  ///
  /// The bands take [levelColors] from the lowest up, starting over when there
  /// are more bands than colors. Without them they run from dark to bright
  /// like a heatmap.
  final bool filled;

  /// Alpha multiplier for the banded fills, applied on top of
  /// [SeriesStyle.opacity].
  final double fillOpacity;

  /// When true, render the level value as a text label on each
  /// contour line.
  final bool labeled;

  /// Optional grid resolution override (cells per axis) for sampling.
  /// Null (default) keeps the pixel-derived grid (`canvas/4`, capped
  /// at 300). Set it to resolve world-scale features the pixel grid
  /// misses when zoomed out.
  final int? resolution;

  /// Maximum [resolution] per axis. The sampler evaluates
  /// `gridResolution²` cells, so unbounded values freeze the UI
  /// isolate (`600²` doubles ≈ 2.9 MB per cached entry). Kept in sync
  /// with `ImplicitSeries.maxResolution`.
  static const int maxResolution = 600;

  /// Minimum [resolution] per axis. Matches the pixel path's floor;
  /// an override exists for denser grids, not coarser ones.
  static const int minResolution = 10;

  /// Style for [labeled] text. When null, uses the stroke color
  /// (or the level color when [levelColors] is set) at the
  /// default label font size.
  final TextStyle? labelStyle;

  /// Creates a contour-plot series that draws level curves of `z = expression`
  /// at each target level in [levels].
  ContourSeries({
    required this.expression,
    this.levels,
    List<Color>? levelColors,
    this.filled = false,
    this.fillOpacity = 0.5,
    this.labeled = false,
    this.labelStyle,
    int? resolution,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  }) : levelColors = (levelColors == null || levelColors.isEmpty)
           ? null
           : levelColors,
       resolution = validateGridResolution(
         resolution,
         min: minResolution,
         max: maxResolution,
       ) {
    final levels = this.levels;
    if (levels != null && levels.isEmpty) {
      throw ArgumentError.value(
        levels,
        'levels',
        'must contain at least one level value',
      );
    }
    if (expression.isEmpty) {
      throw ArgumentError.value(expression, 'expression', 'must not be empty');
    }
    for (final z in levels ?? const <double>[]) {
      // NaN/Inf levels never match — fail loud instead of drawing nothing.
      requireFinite(z, 'levels');
    }
    requireRange01(fillOpacity, 'fillOpacity');
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates targets and opacity.
  ContourSeries copyWith({
    String? expression,
    List<double>? levels,
    bool clearLevels = false,
    List<Color>? levelColors,
    bool clearLevelColors = false,
    bool? filled,
    double? fillOpacity,
    bool? labeled,
    TextStyle? labelStyle,
    bool clearLabelStyle = false,
    int? resolution,
    bool clearResolution = false,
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
  }) => ContourSeries(
    expression: expression ?? this.expression,
    levels: clearLevels ? null : (levels ?? this.levels),
    levelColors: clearLevelColors ? null : (levelColors ?? this.levelColors),
    filled: filled ?? this.filled,
    fillOpacity: fillOpacity ?? this.fillOpacity,
    labeled: labeled ?? this.labeled,
    labelStyle: clearLabelStyle ? null : (labelStyle ?? this.labelStyle),
    resolution: clearResolution ? null : (resolution ?? this.resolution),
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

  /// Equatable fields: all configuration that affects rendering or identity.
  @override
  List<Object?> get props => [
    expression,
    levels,
    levelColors,
    filled,
    fillOpacity,
    labeled,
    labelStyle,
    resolution,
    ...baseProps,
  ];

  /// Default legend label: the expression itself.
  @override
  String defaultLabel(int index) => expression;
}
