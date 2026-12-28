part of 'curve_sampler.dart';

/// Asynchronously adaptively sample a function using a batched expression evaluator.
/// Extends package:plotter with an async/batch evaluation entry point.
Future<SampledCurve> _sampleFunctionBatchAsyncImpl({
  required PlotRenderContext ctx,
  required FunctionSeries series,
  required Future<List<double>> Function(String expression, List<double> xs)
  evalBatch,
  Future<List<double>> Function(String expression, List<double> xs)?
  evalPredicate,
  int? sampleCount,
  bool buildPois = true,
}) async {
  // Same contract as the direct lane: one expression per sampled curve.
  // A list plot must be expanded by SyncExpressionSampler first; .first
  // would silently sample only the first element in release builds.
  assert(
    series.expressions.length == 1,
    'CurveSampling.sampleFunctionBatchAsync requires series.expressions.first; '
    'expand `expressions` via SyncExpressionSampler first.',
  );
  if (series.expressions.length != 1) {
    throw ArgumentError.value(
      series.expressions.length,
      'series.expressions',
      'sampleFunctionBatchAsync handles one expression; expand lists via SyncExpressionSampler first',
    );
  }
  final xRange = ctx.xRange;
  final expression = rewriteSweepVariable(
    series.expressions.first,
    series.variable,
  );
  // Resolve clips as expressions (like the sync lane), not just
  // numeric literals — `xMin: 'a'` with a parameter `a` must clip.
  // Null/literal clips resolve synchronously with zero awaits: yielding
  // here would let a newer sample() supersede this one before its first
  // eval is even queued, breaking latest-wins choreography (and adding
  // two microtask hops to every hot frame). Only genuine expression
  // clips take the async path.
  final double? literalXMin = series.xMin == null
      ? double.negativeInfinity
      : double.tryParse(series.xMin!);
  final double? literalXMax = series.xMax == null
      ? double.infinity
      : double.tryParse(series.xMax!);
  final double userXMin;
  final double userXMax;
  if (literalXMin != null && literalXMax != null) {
    userXMin = literalXMin;
    userXMax = literalXMax;
  } else {
    userXMin = await fn_kernel.resolveClipBoundAsync(
      evalBatch,
      series.xMin,
      double.negativeInfinity,
    );
    userXMax = await fn_kernel.resolveClipBoundAsync(
      evalBatch,
      series.xMax,
      double.infinity,
    );
  }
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
    return const SampledCurve([], []);
  }
  double walkX(double t) => logX
      ? geometricLerp(domain.lo, domain.hi, t)
      : domain.lo + t * (domain.hi - domain.lo);

  double mapY(double y) => ctx.mapYForAxis(y, series.yAxis);

  /// Values of the function, NaN where it has none that can be drawn.
  Future<List<double>> valuesAt(List<double> xs) async {
    final ys = await evalBatch(expression, xs);
    final condition = rewriteNullableSweepVariable(
      series.domainPredicate,
      series.variable,
    );
    final allowed = evalPredicate == null || condition == null
        ? null
        : await evalPredicate(condition, xs);
    return _drawableValues(xs, ys, allowed, logX: logX, logY: logY);
  }

  if (sampleCount != null) {
    final count = fn_kernel.interactiveFunctionBaseCount(sampleCount);
    final xs = List<double>.generate(
      count,
      (i) => count == 1 ? walkX(0.5) : walkX(i / (count - 1)),
    );
    final points = _pointsAt(xs, await valuesAt(xs));

    // A preview while something moves gets by with the samples it has. Every
    // further look would be another round trip to the evaluator.
    final pieces = CurveBreakSearch(_samplesOf(points), mapY: mapY).finish();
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
  final basePoints = _pointsAt(baseXs, await valuesAt(baseXs));
  final middles = _middlesOf(basePoints, logX: logX);
  final middleYs = middles.isEmpty
      ? const <double>[]
      : await valuesAt([for (final m in middles) m.x]);
  final points = _withMiddles(ctx, series.yAxis, basePoints, middles, middleYs);
  final pieces = await _findPiecesAsync(points, mapY, valuesAt);
  return _buildFunctionCurve(
    ctx: ctx,
    series: series,
    pieces: pieces,
    buildPois: buildPois,
  );
}
