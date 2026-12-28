part of 'curve_sampler.dart';

double _evaluate(
  ExpressionParser parser,
  String expression,
  double x,
  Map<String, double> parameters,
) => parser.valueAt(expression, x, parameters);

/// The values of [expression] at each of [xs], and NaN where [predicate] does
/// not hold.
List<double> _valuesInDomain(
  ExpressionParser parser,
  String expression,
  String? predicate,
  List<double> xs,
  Map<String, double> parameters,
) {
  final values = parser.valuesAt(expression, xs, parameters);
  if (predicate == null) return values;
  final inside = parser.valuesAt(predicate, xs, parameters);
  return [
    for (var i = 0; i < values.length; i++)
      inside[i] != 0 && inside[i].isFinite ? values[i] : double.nan,
  ];
}

/// Returns a `rangeDegenerate` diagnostic when [series] samples to an
/// empty degenerate frame under [ctx] / [parameters] — the exact
/// early-return conditions of the direct lanes below — else null.
///
/// The direct lanes return bare curves/grids with no diagnostic slot,
/// so sync callers invoke this when the sampled result has no
/// renderable points to surface the typed cause on the [PlotFrame]
/// instead of reporting a silently-complete frame. [ImplicitSeries]
/// and [ContourSeries] grids have no range and never produce this
/// diagnostic: an empty grid stays a clean empty.
PlotFrameDiagnostic? _degenerateDiagnosticImpl({
  required PlotRenderContext ctx,
  required PlotSeries series,
  required ExpressionParser parser,
  required PlotParameters parameters,
}) {
  final numericParameters = parameters.values;
  final range = switch (series) {
    FunctionSeries() => _functionDegenerate(
      ctx,
      series,
      parser,
      numericParameters,
    ),
    ParametricSeries() => _parametricDegenerate(
      parser,
      series,
      numericParameters,
    ),
    PolarSeries() => _polarDegenerate(parser, series, numericParameters),
    _ => null,
  };
  return range ?? formulaDiagnostic(series, parser, numericParameters);
}

/// Degenerate-range check mirroring [_doSampleFunction]'s early return.
PlotFrameDiagnostic? _functionDegenerate(
  PlotRenderContext ctx,
  FunctionSeries series,
  ExpressionParser parser,
  Map<String, double> numericParameters,
) {
  final userXMin = series.xMin != null
      ? _evaluate(parser, series.xMin!, 0.0, numericParameters)
      : double.negativeInfinity;
  final userXMax = series.xMax != null
      ? _evaluate(parser, series.xMax!, 0.0, numericParameters)
      : double.infinity;
  final xRange = ctx.xRange;
  final marginX = xRange.range * PlotConstants.overdrawRatio;
  var xMin = xRange.min - marginX;
  var xMax = xRange.max + marginX;
  if (userXMin.isFinite && xMin < userXMin) xMin = userXMin;
  if (userXMax.isFinite && xMax > userXMax) xMax = userXMax;
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  if (xMin >= xMax || xMin.isNaN || xMax.isNaN || (logX && xMax <= 0)) {
    return const PlotFrameDiagnostic(
      cause: PlotFrameFailureCause.rangeDegenerate,
      message: 'function range is degenerate',
    );
  }
  return null;
}

/// Degenerate-range check mirroring [sampleParametric]'s early return.
PlotFrameDiagnostic? _parametricDegenerate(
  ExpressionParser parser,
  ParametricSeries series,
  Map<String, double> numericParameters,
) {
  final tMin = _evaluate(parser, series.tMin, 0.0, numericParameters);
  final tMax = _evaluate(parser, series.tMax, 0.0, numericParameters);
  if (tMin.isNaN ||
      tMax.isNaN ||
      !tMin.isFinite ||
      !tMax.isFinite ||
      tMin >= tMax) {
    return const PlotFrameDiagnostic(
      cause: PlotFrameFailureCause.rangeDegenerate,
      message: 'parametric range is degenerate',
    );
  }
  return null;
}

/// Degenerate-range check mirroring [samplePolar]'s early return.
PlotFrameDiagnostic? _polarDegenerate(
  ExpressionParser parser,
  PolarSeries series,
  Map<String, double> numericParameters,
) {
  final bounds = resolvePolarBoundsSync(
    series,
    evaluate: (expr) => _evaluate(parser, expr, 0.0, numericParameters),
  );
  if (!isUsablePolarRange(bounds)) {
    return const PlotFrameDiagnostic(
      cause: PlotFrameFailureCause.rangeDegenerate,
      message: 'polar range is degenerate',
    );
  }
  return null;
}
