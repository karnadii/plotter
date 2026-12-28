part of 'plot_series.dart';

/// An ODE direction field and trajectories for y' = f(x, y)
///
/// [expression] is evaluated as a function of `x` and `y` — the
/// sampler injects both as keys in the parser's `parameters` map
/// (the same convention as [VectorFieldSeries] and
/// [HeatmapSeries]). The positional `x` argument passed to the
/// parser is `0.0`; reference `x` and `y` in the expression body,
/// not the positional argument.
///
/// [initialConditions] is a list of `Offset(x0, y0)` starting
/// points. Each one is integrated forward and backward with RK4
/// until it leaves the viewport or the slope becomes non-finite.

final class SlopeFieldSeries extends PlotSeries {
  /// Expression string for `y' = f(x, y)` — the slope at each grid point.
  final String expression;

  /// Grid resolution: number of slope ticks along the longer viewport axis (default 20).
  final int resolution;

  /// `(x0, y0)` starting points for integrated trajectories; empty for field-only rendering.
  final List<Offset> initialConditions;

  /// Approximate number of RK4 integration steps per trajectory
  /// in each direction (forward + backward) across the visible
  /// x-range. The actual visible sample count stays roughly
  /// constant when zooming. Default 200. Raise for stiff or
  /// rapidly-oscillating expressions; lower for cheap
  /// quick-and-dirty trajectories.
  final int? stepCount;

  /// Stroke color for the integration trajectories. When null,
  /// falls back to the assigned palette color (same as the
  /// field arrows).
  final Color? trajectoryColor;

  /// Stroke width for the integration trajectories. When null,
  /// falls back to `series.style?.lineWidth ?? 1.0`.
  final double? trajectoryWidth;

  /// Maximum integration steps per trajectory per direction. Each step
  /// costs up to 7 parser evaluations on the UI isolate; uncapped values
  /// (e.g. `1 << 30`) hang the frame budget.
  static const int maxStepCount = 2000;

  /// Maximum trajectory seed count. Cost multiplies by
  /// [maxStepCount] per seed.
  static const int maxInitialConditions = 64;

  /// Multiplier on the assigned palette color for the field
  /// arrows (default 0.4 — slope ticks render fainter than the
  /// trajectories so the eye is pulled to the integrated
  /// curves). Composed with `series.style.opacity`; the
  /// effective alpha is `fieldOpacity * style.opacity`.
  final double fieldOpacity;

  /// Stroke width for the slope-field ticks (default null →
  /// 1.0 px). Set higher for a "thick grid" look; the value is
  /// in logical pixels and not affected by viewport zoom.
  final double? fieldLineWidth;

  /// Whether slope ticks carry arrowheads (default true). A direction
  /// field is strictly undirected (slope only, no arrow of time), so
  /// hosts that want the honest rendering pass false.
  final bool showArrowheads;

  /// Creates a slope-field series that draws direction ticks and (optionally)
  /// RK4-integrated trajectories from [initialConditions].
  SlopeFieldSeries({
    required this.expression,
    this.resolution = 20,
    this.initialConditions = const [],
    this.stepCount,
    this.trajectoryColor,
    this.trajectoryWidth,
    this.fieldOpacity = 0.4,
    this.fieldLineWidth,
    this.showArrowheads = true,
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
    if (stepCount != null) {
      requirePositive(stepCount!, 'stepCount');
    }
    if (stepCount != null && stepCount! > maxStepCount) {
      throw ArgumentError.value(
        stepCount,
        'stepCount',
        'must be at most $maxStepCount (UI-isolate evaluation budget)',
      );
    }
    if (initialConditions.length > maxInitialConditions) {
      throw ArgumentError.value(
        initialConditions.length,
        'initialConditions',
        'at most $maxInitialConditions seeds (UI-isolate evaluation budget)',
      );
    }
    if (trajectoryWidth != null) {
      requirePositive(trajectoryWidth!, 'trajectoryWidth');
    }
    requireRange01(fieldOpacity, 'fieldOpacity');
    if (fieldLineWidth != null) {
      requirePositive(fieldLineWidth!, 'fieldLineWidth');
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates densities, budgets, and
  /// opacity.
  SlopeFieldSeries copyWith({
    String? expression,
    int? resolution,
    List<Offset>? initialConditions,
    int? stepCount,
    bool clearStepCount = false,
    Color? trajectoryColor,
    bool clearTrajectoryColor = false,
    double? trajectoryWidth,
    bool clearTrajectoryWidth = false,
    double? fieldOpacity,
    double? fieldLineWidth,
    bool clearFieldLineWidth = false,
    bool? showArrowheads,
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
  }) => SlopeFieldSeries(
    expression: expression ?? this.expression,
    resolution: resolution ?? this.resolution,
    initialConditions: initialConditions ?? this.initialConditions,
    stepCount: clearStepCount ? null : (stepCount ?? this.stepCount),
    trajectoryColor: clearTrajectoryColor
        ? null
        : (trajectoryColor ?? this.trajectoryColor),
    trajectoryWidth: clearTrajectoryWidth
        ? null
        : (trajectoryWidth ?? this.trajectoryWidth),
    fieldOpacity: fieldOpacity ?? this.fieldOpacity,
    fieldLineWidth: clearFieldLineWidth
        ? null
        : (fieldLineWidth ?? this.fieldLineWidth),
    showArrowheads: showArrowheads ?? this.showArrowheads,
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
    resolution,
    initialConditions,
    stepCount,
    trajectoryColor,
    trajectoryWidth,
    fieldOpacity,
    fieldLineWidth,
    showArrowheads,
    ...baseProps,
  ];

  /// Default legend label in derivative notation, e.g. `y' = sin(x*y)`.
  @override
  String defaultLabel(int index) => "y' = $expression";
}
