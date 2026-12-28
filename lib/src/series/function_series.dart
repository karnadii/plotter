part of 'plot_series.dart';

/// A y = f(x) curve.
///
/// [expressions] is a list of one or more pre-expanded expression
/// strings evaluated by the plot's [ExpressionParser] for every
/// pixel column inside the current viewport. The host is
/// responsible for expanding list expressions like `[1, 2, 3] * x`
/// into `['1*x', '2*x', '3*x']` before constructing the series;
/// each sub-curve then runs the full adaptive sampler, asymptote
/// detection, and POI detection independently.
/// Use [FunctionSeries.family] for multiple pre-expanded expressions
/// (`['1*x', '2*x', '3*x']`). Use [SeriesStyle.listColors] to assign a
/// distinct color to each sub-curve; when that is null, the painter falls
/// back to the palette + opacity ramp.
///
/// Use [areaFill] to draw a shaded region between the curve and
/// the X axis (or a [PlotAreaFill.baseline] value).
///
/// See `MathParser` for what a formula can hold.
final class FunctionSeries extends PlotSeries {
  /// One or more pre-expanded expression strings. Each entry
  /// becomes a sub-curve rendered independently.
  final List<String> expressions;

  /// Optional explicit lower x-bound (expression string). When null, the sampler spans the viewport.
  final String? xMin;

  /// Optional explicit upper x-bound (expression string). When null, the sampler spans the viewport.
  final String? xMax;

  /// Optional area-fill configuration shading the region between the curve and a baseline.
  final PlotAreaFill? areaFill;

  /// Optional predicate expression evaluated with the [variable]; non-positive,
  /// zero, or non-finite values drop the sample.
  final String? domainPredicate;

  /// Name that stands for the horizontal axis in the formulas, usually `x`.
  ///
  /// `FunctionSeries(expression: 'sin(u)', variable: 'u')` draws the same
  /// curve as `sin(x)`.
  final String variable;

  /// Creates a single `y = f(x)` curve from [expression].
  FunctionSeries({
    required String expression,
    this.xMin,
    this.xMax,
    this.domainPredicate,
    super.id,
    super.visible,
    this.variable = 'x',
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    this.areaFill,
  }) : expressions = [expression];

  /// Creates a `y = f(x)` family series from one or more pre-expanded [expressions].
  FunctionSeries.family({
    required this.expressions,
    this.xMin,
    this.xMax,
    this.domainPredicate,
    super.id,
    super.visible,
    this.variable = 'x',
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    this.areaFill,
  }) : assert(
         expressions.isNotEmpty,
         'FunctionSeries.family: `expressions` must contain at least one entry.',
       ) {
    if (expressions.isEmpty) {
      throw ArgumentError.value(
        expressions,
        'expressions',
        'must contain at least one entry',
      );
    }
  }

  /// Builds a `y = f(x)` series whose expression is the piecewise-linear
  /// interpolation of pre-sampled `(x, y)` values.
  ///
  /// Points are sorted by x and non-finite samples are dropped; duplicate
  /// x values collapse to the last sample. The generated expression uses
  /// the parser's piecewise syntax (`{condition: value; …; default}`), so
  /// every downstream lane (sync, batch, cache and POI detection) sees an
  /// ordinary [FunctionSeries] — no separate sampled-value path is needed.
  /// [xMin]/[xMax] are pinned to the sampled domain so the curve does not
  /// extrapolate beyond the data. A single sample produces a constant
  /// function with no pinned bounds (no domain exists to pin).
  ///
  /// Throws [ArgumentError] when no finite samples remain. All styling and
  /// domain/fill parameters mirror [FunctionSeries].
  factory FunctionSeries.fromSampledValues(
    Iterable<Offset> values, {
    String variable = 'x',
    String? domainPredicate,
    String? label,
    SeriesStyle? style,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide yAxis = YAxisSide.left,
    bool showInLegend = true,
    Object? id,
    bool visible = true,
    PlotAreaFill? areaFill,
  }) {
    final samples = values.where((p) => p.dx.isFinite && p.dy.isFinite).toList()
      ..sort((a, b) => a.dx.compareTo(b.dx));
    if (samples.isEmpty) {
      throw ArgumentError.value(values, 'values', 'no finite samples');
    }
    // Collapse duplicate x values (keep the last sample at each x).
    final unique = <Offset>[];
    for (final p in samples) {
      if (unique.isNotEmpty && unique.last.dx == p.dx) {
        unique[unique.length - 1] = p;
      } else {
        unique.add(p);
      }
    }
    final v = variable;
    final buf = StringBuffer('{');
    for (var i = 0; i < unique.length - 1; i++) {
      final a = unique[i];
      final b = unique[i + 1];
      final slope = (b.dy - a.dy) / (b.dx - a.dx);
      buf.write('$v <= ${b.dx}: ${a.dy} + $slope * ($v - ${a.dx}); ');
    }
    buf.write('${unique.last.dy}}');
    return FunctionSeries(
      expression: buf.toString(),
      xMin: unique.length > 1 ? '${unique.first.dx}' : null,
      xMax: unique.length > 1 ? '${unique.last.dx}' : null,
      variable: variable,
      domainPredicate: domainPredicate,
      label: label,
      style: style,
      color: color,
      lineWidth: lineWidth,
      dashPattern: dashPattern,
      yAxis: yAxis,
      showInLegend: showInLegend,
      id: id,
      visible: visible,
      areaFill: areaFill,
    );
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; `color`/`lineWidth`/`dashPattern` merge into [style] per
  /// the constructor's shortcut rule and cannot clear a merged value
  /// (pass a replacement `style` to reset those).
  FunctionSeries copyWith({
    List<String>? expressions,
    String? xMin,
    bool clearXMin = false,
    String? xMax,
    bool clearXMax = false,
    String? domainPredicate,
    bool clearDomainPredicate = false,
    Object? id,
    bool clearId = false,
    bool? visible,
    String? variable,
    PlotAreaFill? areaFill,
    bool clearAreaFill = false,
    String? label,
    bool clearLabel = false,
    SeriesStyle? style,
    bool clearStyle = false,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide? yAxis,
    bool? showInLegend,
  }) => FunctionSeries.family(
    expressions: expressions ?? this.expressions,
    xMin: clearXMin ? null : (xMin ?? this.xMin),
    xMax: clearXMax ? null : (xMax ?? this.xMax),
    domainPredicate: clearDomainPredicate
        ? null
        : (domainPredicate ?? this.domainPredicate),
    id: clearId ? null : (id ?? super.id),
    visible: visible ?? super.visible,
    variable: variable ?? this.variable,
    areaFill: clearAreaFill ? null : (areaFill ?? this.areaFill),
    label: clearLabel ? null : (label ?? this.label),
    style: clearStyle ? null : (style ?? this.style),
    color: color,
    lineWidth: lineWidth,
    dashPattern: dashPattern,
    yAxis: yAxis ?? this.yAxis,
    showInLegend: showInLegend ?? this.showInLegend,
  );

  /// Equatable fields: all configuration that affects rendering or identity.
  @override
  List<Object?> get props => [
    expressions,
    xMin,
    xMax,
    domainPredicate,
    variable,
    areaFill,
    ...baseProps,
  ];

  /// The expression, or the one at [index] in a family.
  @override
  String? defaultLabel(int index) => expressions.length == 1
      ? expressions.first
      : expressions.elementAtOrNull(index);
}
