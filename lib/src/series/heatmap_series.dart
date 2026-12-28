part of 'plot_series.dart';

/// A scalar field series z = f(x,y) rendered as a heatmap.
///
/// [expression] is evaluated as a function of `x` and `y` — the
/// sampler injects both as keys in the parser's `parameters` map
/// (the same convention as [VectorFieldSeries] and the implicit
/// sampler's grid walker). The positional `x` argument passed to
/// the parser is `0.0`; reference `x` and `y` in the expression
/// body, not the positional argument.
///
/// **Color domain:** [minZ] maps to the first of [colors] and [maxZ] to the
/// last. A bound that is left out follows the values in view. Values outside
/// the domain take the end colors. When both bounds are equal, `z >= minZ`
/// takes the last color and everything else the first.
///
/// **Missing values:** sampled `z` values that are non-finite
/// (NaN / ±Inf) are rendered as transparent — they don't
/// participate in color mapping and leave the underlying canvas
/// untouched.

final class HeatmapSeries extends PlotSeries {
  /// Math expression in `x` and `y` evaluated to produce the scalar field `z`.
  final String expression;

  /// How many cells to divide each axis into, or null for cells of about six
  /// pixels.
  ///
  /// Without a number the cells get larger while something moves.
  final int? resolution;

  /// Value that takes the first color, or null for the lowest value in view.
  ///
  /// Set both bounds to keep the colors still while the plot pans or a
  /// parameter moves.
  final double? minZ;

  /// Value that takes the last color, or null for the highest value in view.
  final double? maxZ;

  /// Palette ramp from `colors.first` to `colors.last`; null falls back to the default heatmap palette.
  final List<Color>? colors;

  /// The most cells along one axis. The field is evaluated for every cell, so
  /// more of them would freeze the app.
  static const int maxResolution = 256;

  /// Creates a heatmap series; throws [ArgumentError] if [resolution] is not
  /// from 1 to [maxResolution].
  HeatmapSeries({
    required this.expression,
    this.resolution,
    this.minZ,
    this.maxZ,
    this.colors,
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
    final resolution = this.resolution;
    if (resolution != null && resolution <= 0) {
      throw ArgumentError.value(resolution, 'resolution', 'must be positive');
    }
    if (resolution != null && resolution > maxResolution) {
      throw ArgumentError.value(
        resolution,
        'resolution',
        'must be at most $maxResolution (resolution² cells per frame)',
      );
    }
    if (colors != null && colors!.isEmpty) {
      throw ArgumentError.value(colors, 'colors', 'must not be empty');
    }
    final minZ = this.minZ;
    final maxZ = this.maxZ;
    if (!(minZ ?? 0).isFinite || !(maxZ ?? 0).isFinite) {
      throw ArgumentError.value(
        (minZ, maxZ),
        'minZ/maxZ',
        'color-domain bounds must be finite',
      );
    }
    if (minZ != null && maxZ != null && maxZ < minZ) {
      throw ArgumentError.value(
        (minZ, maxZ),
        'minZ/maxZ',
        'maxZ must not be less than minZ (got minZ=$minZ, maxZ=$maxZ)',
      );
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates resolution and the color
  /// domain.
  HeatmapSeries copyWith({
    String? expression,
    int? resolution,
    bool clearResolution = false,
    double? minZ,
    bool clearMinZ = false,
    double? maxZ,
    bool clearMaxZ = false,
    List<Color>? colors,
    bool clearColors = false,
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
  }) => HeatmapSeries(
    expression: expression ?? this.expression,
    resolution: clearResolution ? null : resolution ?? this.resolution,
    minZ: clearMinZ ? null : (minZ ?? this.minZ),
    maxZ: clearMaxZ ? null : (maxZ ?? this.maxZ),
    colors: clearColors ? null : (colors ?? this.colors),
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
  List<Object?> get props => [
    expression,
    resolution,
    minZ,
    maxZ,
    colors,
    ...baseProps,
  ];

  @override
  String defaultLabel(int index) => expression;
}
