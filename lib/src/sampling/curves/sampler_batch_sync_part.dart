part of 'curve_sampler.dart';

/// Synchronously adaptively samples a function using a batched evaluator.
///
/// This is the synchronous counterpart to
/// [sampleFunctionBatchAsync]. Keeping both entry points in the package
/// prevents host samplers from reimplementing midpoint refinement,
/// asymptote handling, and domain clipping.
SampledCurve _sampleFunctionBatchSyncImpl({
  required PlotRenderContext ctx,
  required FunctionSeries series,
  required List<double> Function(String expression, List<double> xs) evalBatch,
  List<double> Function(String expression, List<double> xs)? evalPredicate,
  int? sampleCount,
  bool buildPois = true,
}) {
  // Mirror the async batch lane and the direct lane: one expression only.
  assert(
    series.expressions.length == 1,
    'CurveSampling.sampleFunctionBatchSync requires series.expressions.first; '
    'expand `expressions` via SyncExpressionSampler first.',
  );
  if (series.expressions.length != 1) {
    throw ArgumentError.value(
      series.expressions.length,
      'series.expressions',
      'sampleFunctionBatchSync handles one expression; expand lists via SyncExpressionSampler first',
    );
  }
  final xRange = ctx.xRange;
  final expression = rewriteSweepVariable(
    series.expressions.first,
    series.variable,
  );
  // Resolve clips as expressions (like the sync lane); see
  // sampleFunctionBatchAsync.
  final userXMin = fn_kernel.resolveClipBoundSync(
    evalBatch,
    series.xMin,
    double.negativeInfinity,
  );
  final userXMax = fn_kernel.resolveClipBoundSync(
    evalBatch,
    series.xMax,
    double.infinity,
  );
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  final domain = fn_kernel.resolveWalkDomain(
    worldMin: xRange.min,
    worldMax: xRange.max,
    logX: logX,
    logMin: ctx.projectionXMin,
    logRange: ctx.projectionXRange,
    userMin: userXMin,
    userMax: userXMax,
  );
  if (domain.lo.isNaN || domain.hi.isNaN || domain.lo >= domain.hi) {
    return SampledCurve(const [], const []);
  }
  double walkX(double t) => logX
      ? geometricLerp(domain.lo, domain.hi, t)
      : domain.lo + t * (domain.hi - domain.lo);

  double mapY(double y) => ctx.mapYForAxis(y, series.yAxis);

  /// Values of the function, NaN where it has none that can be drawn.
  List<double> valuesAt(List<double> xs) {
    final ys = evalBatch(expression, xs);
    final condition = rewriteNullableSweepVariable(
      series.domainPredicate,
      series.variable,
    );
    final allowed = evalPredicate == null || condition == null
        ? null
        : evalPredicate(condition, xs);
    return _drawableValues(xs, ys, allowed, logX: logX, logY: logY);
  }

  if (sampleCount != null) {
    final count = fn_kernel.interactiveFunctionBaseCount(sampleCount);
    final xs = List<double>.generate(
      count,
      (i) => count == 1 ? walkX(0.5) : walkX(i / (count - 1)),
    );
    final points = _pointsAt(xs, valuesAt(xs));

    final pieces = _findPieces(points, mapY, valuesAt);
    return _buildFunctionCurve(
      ctx: ctx,
      series: series,
      pieces: pieces,
      buildPois: buildPois,
    );
  }

  final evalRange = domain.hi - domain.lo;
  final steps = CurveSampling.calculateSteps(
    evalRange,
    ctx.size.width * (1.0 + 2 * PlotConstants.overdrawRatio),
  );
  final baseXs = List<double>.generate(steps + 1, (i) => walkX(i / steps));
  final basePoints = _pointsAt(baseXs, valuesAt(baseXs));
  final middles = _middlesOf(basePoints, logX: logX);
  final middleYs = middles.isEmpty
      ? const <double>[]
      : valuesAt([for (final m in middles) m.x]);
  final points = _withMiddles(ctx, series.yAxis, basePoints, middles, middleYs);
  final pieces = _findPieces(points, mapY, valuesAt);
  return _buildFunctionCurve(
    ctx: ctx,
    series: series,
    pieces: pieces,
    buildPois: buildPois,
  );
}
