part of 'curve_sampler.dart';

/// Samples a [PolarSeries] (r(θ)) across its θ-range into a stroked
/// curve; cached in [holder] once the parser reports ready.
/// Degenerate ranges yield an empty curve with no diagnostic (see
/// [sampleFunction]).
SampledCurve _samplePolarImpl(
  PlotRenderContext ctx,
  PolarSeries series,
  ExpressionParser parser,
  PlotParameters parameters, {
  required CurveCacheHolder holder,
  double stepScale = 1.0,
}) {
  // List plots are expanded by SyncExpressionSampler
  // before reaching here. Runtime throw: in release a points-form
  // series would crash on `rExpressions!` below.
  assert(
    series.rExpressions != null,
    'CurveSampling.samplePolar requires rExpression; '
    'expand `rExpressions` via SyncExpressionSampler first.',
  );
  if (series.rExpressions == null) {
    throw ArgumentError(
      'CurveSampling.samplePolar requires rExpressions; points-form '
      'series bypass sampling (rendered directly from source.points).',
    );
  }
  // Resolve parameter-dependent angle bounds before the validity guard,
  // using the same evaluator the batch lanes use. Numeric literals and
  // absent expressions are a no-op (resolver returns the same instance).
  final bounds = resolvePolarBoundsSync(
    series,
    evaluate: (expr) => _evaluate(parser, expr, 0, parameters.values),
  );
  parameters = withoutSweep(parameters, 'theta');
  final thetaRange = bounds.max - bounds.min;
  // Reject invalid ranges before sampling, mirroring
  // sampleParametric. A NaN bound (e.g. unparseable thetaMin in a
  // malformed expression) produced a NaN canvas-coordinate storm
  // and a single asymptote segment bridging the whole viewport.
  if (!isUsablePolarRange(bounds)) {
    return const SampledCurve([], []);
  }
  final canvasWidth = ctx.size.width;
  final canvasHeight = ctx.size.height;
  final expression = series.rExpressions!.first;
  // Include the predicate (theta bounds are doubles already in the
  // numeric key fields below).
  final combinedExpression = 'polar:$expression|dp=${series.domainPredicate}';
  final thetaMin = bounds.min;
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
    xMin: thetaMin,
    xRange: thetaRange,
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
      [expression, series.domainPredicate],
      parameters,
      parser,
    ),
    parameterSpace: true,
    stepScale: stepScale,
  );

  final cache = holder.polarCache;
  final cached = _lookup(cache, key);
  if (cached != null) return cached;

  final sampler = _doSamplePolar(
    ctx,
    series,
    parser,
    bounds.min,
    thetaRange,
    parameters,
    stepScale: stepScale,
  );
  // Only cache if the parser reports it has finished any pending
  // async work; see `ExpressionParser.isReady` and the symmetric
  // check in `sampleFunction`.
  if (parser.isReady) _insert(cache, holder, key, sampler);
  return sampler;
}

SampledCurve _doSamplePolar(
  PlotRenderContext ctx,
  PolarSeries series,
  ExpressionParser parser,
  double thetaMin,
  double thetaRange,
  PlotParameters parameters, {
  double stepScale = 1.0,
}) {
  final steps = CurveSampling.calculateSteps(
    thetaRange,
    ctx.size.width,
    parameterSpace: true,
    stepScale: stepScale,
  );
  final asymptoteThreshold = ctx.size.height * 4;
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  final numericParameters = parameters.values;
  final rExpression = series.rExpressions!.first;

  List<SampledPoint> pointsAt(List<double> thetas) {
    final rs = _valuesInDomain(
      parser,
      rExpression,
      series.domainPredicate,
      thetas,
      numericParameters,
    );
    return [
      for (final (i, r) in rs.indexed)
        if (r.isFinite)
          () {
            final x = r * math.cos(thetas[i]);
            final y = r * math.sin(thetas[i]);
            return SampledPoint(
              x: x,
              y: y,
              valid: isLogRepresentable(logX: logX, logY: logY, x: x, y: y),
            );
          }()
        else
          const SampledPoint(x: double.nan, y: double.nan, valid: false),
    ];
  }

  final thetas = <double>[
    for (var i = 0; i <= steps; i++) thetaMin + (i / steps) * thetaRange,
  ];
  final refined = _refineParameterSpace(
    ctx: ctx,
    parameters: thetas,
    base: pointsAt(thetas),
    pointsAt: pointsAt,
    yAxis: series.yAxis,
    asymptoteThreshold: asymptoteThreshold,
    maxPasses: _refinementPasses(stepScale),
  );
  return SampledCurve(refined.points, refined.segmentStarts, pois: const []);
}
