part of 'curve_sampler.dart';

/// Samples a [ParametricSeries] (x(t), y(t)) across its t-range into
/// a stroked curve; cached in [holder] once the parser reports ready.
/// Degenerate ranges yield an empty curve with no diagnostic (see
/// [sampleFunction]).
SampledCurve _sampleParametricImpl(
  PlotRenderContext ctx,
  ParametricSeries series,
  ExpressionParser parser,
  PlotParameters parameters, {
  required CurveCacheHolder holder,
  double stepScale = 1.0,
}) {
  // List plots are expanded by SyncExpressionSampler
  // before reaching here. Runtime throw: in release mismatched
  // lists would silently sample the wrong pairing.
  assert(
    series.xExpressions.length == 1 && series.yExpressions.length == 1,
    'CurveSampling.sampleParametric requires xExpression & yExpression; '
    'expand `xExpressions` / `yExpressions` via SyncExpressionSampler first.',
  );
  if (series.xExpressions.length != 1 || series.yExpressions.length != 1) {
    throw ArgumentError(
      'CurveSampling.sampleParametric requires single x/y expressions; '
      'expand lists via SyncExpressionSampler first.',
    );
  }
  final numericParameters = parameters.values;
  final tMin = _evaluate(parser, series.tMin, 0.0, numericParameters);
  final tMax = _evaluate(parser, series.tMax, 0.0, numericParameters);

  if (tMin.isNaN ||
      tMax.isNaN ||
      !tMin.isFinite ||
      !tMax.isFinite ||
      tMin >= tMax) {
    return const SampledCurve([], []);
  }

  parameters = withoutSweep(parameters, series.variable);
  final tRange = tMax - tMin;
  final canvasWidth = ctx.size.width;
  final canvasHeight = ctx.size.height;
  final xExpression = rewriteSweepVariable(
    series.xExpressions.first,
    series.variable,
  );
  final yExpression = rewriteSweepVariable(
    series.yExpressions.first,
    series.variable,
  );
  // Include the predicate, t-bound strings and parameter name so two
  // series that differ only in sweep-variable naming cannot share a cache
  // entry (see sampleFunction).
  final combinedExpression =
      'para:$xExpression|$yExpression|dp=${series.domainPredicate}'
      '|tMin=${series.tMin}|tMax=${series.tMax}'
      '|param=${series.variable}';
  final padding = ctx.config.padding;
  final yAxis = series.yAxis;
  final rightYAxis = ctx.config.rightYAxis;
  final scale = ctx.config.scale;
  final lockAspectRatio = ctx.config.viewport.lockAspectRatio;
  final parserId = identityHashCode(parser);
  final yRange = ctx.yRangeFor(series.yAxis);

  final xRange = ctx.xRange;

  final key = _CacheKey(
    expression: combinedExpression,
    xMin: tMin,
    xRange: tRange,
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    adjustedXMin: xRange.min,
    adjustedXRange: xRange.range,
    adjustedYMin: yRange.min,
    adjustedYRange: yRange.range,
    padLeft: padding.left,
    padTop: padding.top,
    padRight: padding.right,
    padBottom: padding.bottom,
    yAxis: yAxis,
    rightYAxis: rightYAxis,
    scale: scale,
    lockAspectRatio: lockAspectRatio,
    parserId: parserId,
    cacheGeneration: parser.cacheGeneration,
    parameters: _parametersOf(
      [xExpression, yExpression, series.domainPredicate],
      parameters,
      parser,
    ),
    parameterSpace: true,
    stepScale: stepScale,
  );

  final cache = holder.parametricCache;
  final cached = _lookup(cache, key);
  if (cached != null) return cached;

  final sampler = _doSampleParametric(
    ctx,
    series,
    parser,
    tMin,
    tRange,
    parameters,
    stepScale: stepScale,
  );
  // Only cache if the parser reports it has finished any pending
  // async work; see `ExpressionParser.isReady` and the symmetric
  // check in `sampleFunction`.
  if (parser.isReady) _insert(cache, holder, key, sampler);

  return sampler;
}

SampledCurve _doSampleParametric(
  PlotRenderContext ctx,
  ParametricSeries series,
  ExpressionParser parser,
  double tMin,
  double tRange,
  PlotParameters parameters, {
  double stepScale = 1.0,
}) {
  final steps = CurveSampling.calculateSteps(
    tRange,
    ctx.size.width,
    parameterSpace: true,
    stepScale: stepScale,
  );
  final asymptoteThreshold = ctx.size.height * 4;
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  final numericParameters = parameters.values;
  final xExpression = rewriteSweepVariable(
    series.xExpressions.first,
    series.variable,
  );
  final yExpression = rewriteSweepVariable(
    series.yExpressions.first,
    series.variable,
  );
  final predicate = rewriteNullableSweepVariable(
    series.domainPredicate,
    series.variable,
  );

  List<SampledPoint> pointsAt(List<double> ts) {
    final xs = _valuesInDomain(
      parser,
      xExpression,
      predicate,
      ts,
      numericParameters,
    );
    final ys = parser.valuesAt(yExpression, ts, numericParameters);
    return [
      for (var i = 0; i < ts.length; i++)
        SampledPoint(
          x: xs[i],
          y: ys[i],
          valid:
              xs[i].isFinite &&
              ys[i].isFinite &&
              isLogRepresentable(logX: logX, logY: logY, x: xs[i], y: ys[i]),
        ),
    ];
  }

  final ts = <double>[
    for (var i = 0; i <= steps; i++) tMin + (i / steps) * tRange,
  ];
  final refined = _refineParameterSpace(
    ctx: ctx,
    parameters: ts,
    base: pointsAt(ts),
    pointsAt: pointsAt,
    yAxis: series.yAxis,
    asymptoteThreshold: asymptoteThreshold,
    maxPasses: _refinementPasses(stepScale),
  );
  return SampledCurve(refined.points, refined.segmentStarts, pois: const []);
}
