part of 'plot_series.dart';

/// A vector field series F(x,y) = `&lt;dx, dy&gt;`
///
/// Evaluates [dxExpression] and [dyExpression] over a grid to render
/// directional arrows.
///
/// [dxExpression] and [dyExpression] are evaluated as functions of
/// `x` and `y` — the sampler injects both as keys in the parser's
/// `parameters` map, the same way [HeatmapSeries] handles its
/// `expression` and the implicit sampler's grid walker does. The
/// positional `x` argument passed to the parser is `0.0` and should
/// not be referenced in the expressions.

final class VectorFieldSeries extends PlotSeries {
  /// Expression for the x-component of the vector field, `dx = f(x, y)`.
  final String dxExpression;

  /// Expression for the y-component of the vector field, `dy = g(x, y)`.
  final String dyExpression;

  /// Grid resolution: number of arrows along the longer viewport axis (default 20).
  final int resolution;

  /// When true (default), every arrow is scaled to the same pixel
  /// length so direction is the only encoded signal — magnitude is
  /// available separately via [magnitudeColors]. Normalized arrows
  /// stay readable near singularities (e.g. `<-y, x>/(x²+y²)`) — the standard
  /// convention for direction/vector field visualization. Set to `false` to
  /// restore true-magnitude scaling where the largest arrow fills
  /// the cell and smaller arrows shrink proportionally.
  final bool normalize;

  /// Optional color ramp keyed on per-sample magnitude
  /// (sqrt(dx² + dy²)). When null, every arrow uses the
  /// assigned palette color (current behavior). When non-null,
  /// each arrow's color is interpolated along this ramp based on
  /// its position in the live `computedMinMagnitude` →
  /// `computedMaxMagnitude` range (from the sampled frame, or the
  /// static [minMagnitude] / [maxMagnitude] when provided).
  final List<Color>? magnitudeColors;

  /// Lower bound for magnitude coloring. When null, the renderer
  /// uses the min of the sampled frame. Has no effect when
  /// [magnitudeColors] is null.
  final double? minMagnitude;

  /// Upper bound for magnitude coloring. When null, the renderer
  /// uses the max of the sampled frame. Has no effect when
  /// [magnitudeColors] is null.
  final double? maxMagnitude;

  /// Creates a vector-field series that draws directional arrows from
  /// `(dxExpression, dyExpression)` evaluated on a grid.
  VectorFieldSeries({
    required this.dxExpression,
    required this.dyExpression,
    this.resolution = 20,
    this.normalize = true,
    this.magnitudeColors,
    this.minMagnitude,
    this.maxMagnitude,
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
    requirePositive(resolution, 'resolution');
    if (magnitudeColors != null && magnitudeColors!.isEmpty) {
      throw ArgumentError.value(
        magnitudeColors,
        'magnitudeColors',
        'must be non-empty when provided',
      );
    }
    if (minMagnitude != null) {
      requireFinite(minMagnitude!, 'minMagnitude');
    }
    if (maxMagnitude != null) {
      requireFinite(maxMagnitude!, 'maxMagnitude');
    }
    if (minMagnitude != null &&
        maxMagnitude != null &&
        maxMagnitude! < minMagnitude!) {
      throw ArgumentError.value(
        (minMagnitude, maxMagnitude),
        'minMagnitude/maxMagnitude',
        'maxMagnitude must not be less than minMagnitude',
      );
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates resolution and the magnitude
  /// bounds.
  VectorFieldSeries copyWith({
    String? dxExpression,
    String? dyExpression,
    int? resolution,
    bool? normalize,
    List<Color>? magnitudeColors,
    bool clearMagnitudeColors = false,
    double? minMagnitude,
    bool clearMinMagnitude = false,
    double? maxMagnitude,
    bool clearMaxMagnitude = false,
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
  }) => VectorFieldSeries(
    dxExpression: dxExpression ?? this.dxExpression,
    dyExpression: dyExpression ?? this.dyExpression,
    resolution: resolution ?? this.resolution,
    normalize: normalize ?? this.normalize,
    magnitudeColors: clearMagnitudeColors
        ? null
        : (magnitudeColors ?? this.magnitudeColors),
    minMagnitude: clearMinMagnitude
        ? null
        : (minMagnitude ?? this.minMagnitude),
    maxMagnitude: clearMaxMagnitude
        ? null
        : (maxMagnitude ?? this.maxMagnitude),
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
    dxExpression,
    dyExpression,
    resolution,
    normalize,
    magnitudeColors,
    minMagnitude,
    maxMagnitude,
    ...baseProps,
  ];

  /// Default legend label: the `(dx, dy)` component pair.
  @override
  String defaultLabel(int index) => '($dxExpression, $dyExpression)';
}
