part of 'curve_sampler.dart';

/// Grid-samples an [ImplicitSeries] over the viewport and packages
/// it as a [SampledImplicitSeries] for the contour renderer;
/// cached in [holder] once the parser reports ready.
SampledImplicitSeries _sampleImplicitImpl(
  PlotRenderContext ctx,
  ImplicitSeries series,
  ExpressionParser parser,
  PlotParameters parameters, {
  required CurveCacheHolder holder,
  double stepScale = 1.0,
}) {
  final xRange = ctx.xRange;
  final yRange = ctx.yRangeFor(series.yAxis);
  final canvasWidth = ctx.size.width;
  final canvasHeight = ctx.size.height;
  final yAxis = series.yAxis;
  final padding = ctx.config.padding;
  final rightYAxis = ctx.config.rightYAxis;
  final scale = ctx.config.scale;
  final lockAspectRatio = ctx.config.viewport.lockAspectRatio;
  final parserId = identityHashCode(parser);

  // Classify the operator and build the rewrite the parser will
  // actually evaluate. The split form (lhs / rhs / operator) is
  // host-classified and trusted as-is; the raw `expression:` form
  // delegates to `parser.resolveImplicit` so any custom parser can
  // override the string-based inference (lifted from
  // `curve_sampler.dart` into `parsing/`).
  final ImplicitResolution resolution;
  final lhs = series.lhsExpression;
  final rhs = series.rhsExpression;
  final hostOperator = series.operator;

  if (lhs != null && rhs != null && hostOperator != null) {
    resolution = (
      operator: hostOperator,
      rewrittenExpression: '($lhs) - ($rhs)',
      operatorExplicit: true,
    );
  } else {
    resolution = parser.resolveImplicit(series.expression!);
  }

  final operator = resolution.operator;
  final rewritten = resolution.rewrittenExpression;

  // `x != 0` has a value, 1 or 0, and would show the one line it excludes.
  final effectiveRewritten = isUndrawable(resolution) ? '0/0' : rewritten;

  final key = _CacheKey(
    // The rewrite alone collides across operators (`=` vs `<=`
    // produce the same `lhs-rhs` string but different sampling). Key on
    // the operator too. The grid resolution is part of the key as
    // well: the same expression sampled at 50² vs 100² cells must not
    // share an entry (stale-grid repro).
    expression:
        'implicit:${operator.symbol}|$effectiveRewritten|grid=${series.resolution}',
    xMin: xRange.min,
    xRange: xRange.range,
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
    // Only the parameters of this formula, so that others can change without
    // sampling it again.
    parameters: _parametersOf([effectiveRewritten], parameters, parser),
    stepScale: stepScale,
  );

  final cache = holder.implicitCache;
  final cached = cache.remove(key);
  if (cached != null) {
    // The values are the same, but the color or the label may not be.
    return cache[key] = cached.source == series
        ? cached
        : SampledImplicitSeries(
            series,
            cached.grid,
            operator: operator,
            rewrittenExpression: effectiveRewritten,
          );
  }

  final grid = _sampleGrid(
    ctx: ctx,
    parser: parser,
    parameters: parameters,
    expression: effectiveRewritten,
    yAxis: yAxis,
    gridResolutionOverride: series.resolution,
    stepScale: stepScale,
  );

  final sampler = SampledImplicitSeries(
    series,
    grid,
    operator: operator,
    rewrittenExpression: effectiveRewritten,
  );

  if (parser.isReady) {
    holder._trackInsert(cache, key, sampler, _gridEntryWeight);
    if (cache.length > holder.maxPerKind) {
      holder._trackEvictOldest(cache, _gridEntryWeight);
    }
    _evictHolderIfOverCap(holder);
  }

  return sampler;
}

/// Find the x-coordinates at which two already-sampled
/// curves cross. The y-values of `a` and `b` are interpolated
/// linearly between matched sample pairs; whenever the y-gap
/// `a.y - b.y` changes sign, a [SampledPoint] stamped with
/// [PoiKind.intersection] is emitted at the linearly-interpolated
/// crossing x. The result is in sampling order; callers that need
/// a stable order must sort by `mathX`.
///
/// Operates entirely on the existing sampled geometry — no engine
/// call, no re-evaluation. If either curve's `points` is empty
/// (or the requested x-domain is empty) the result is empty.
List<SampledPoint> _sampleIntersectionsImpl(
  SampledCurve a,
  SampledCurve b, {
  required double xMin,
  required double xMax,
}) {
  return curve_ix_kernel.sampleIntersections(a, b, xMin: xMin, xMax: xMax);
}

/// Grid-samples a [ContourSeries] over the viewport and packages
/// it as a [SampledContourSeries] for contour-line extraction;
/// cached in [holder] once the parser reports ready.
SampledContourSeries _sampleContourImpl(
  PlotRenderContext ctx,
  ContourSeries series,
  ExpressionParser parser,
  PlotParameters parameters, {
  required CurveCacheHolder holder,
  double stepScale = 1.0,
}) {
  final xRange = ctx.xRange;
  final yRange = ctx.yRangeFor(series.yAxis);
  final canvasWidth = ctx.size.width;
  final canvasHeight = ctx.size.height;
  final yAxis = series.yAxis;
  final padding = ctx.config.padding;
  final rightYAxis = ctx.config.rightYAxis;
  final scale = ctx.config.scale;
  final lockAspectRatio = ctx.config.viewport.lockAspectRatio;
  final parserId = identityHashCode(parser);

  final rewritten = series.expression;

  final key = _CacheKey(
    // Filtered like the other lanes so unrelated animated params do
    // not evict contour entries. The key pins the grid resolution
    // alongside the expression: the same expression sampled at
    // different `resolution` values must not share an entry.
    expression:
        'contour:$rewritten:${series.levels?.join(",")}|grid=${series.resolution}',
    xMin: xRange.min,
    xRange: xRange.range,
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
    parameters: _parametersOf([rewritten], parameters, parser),
    stepScale: stepScale,
  );

  final cache = holder.contourCache;
  final cached = cache.remove(key);
  if (cached != null) {
    // The values are the same, but the colors or the label may not be.
    return cache[key] = cached.source == series
        ? cached
        : SampledContourSeries(series, cached.grid, levels: cached.levels);
  }

  // Every level is traced and filled on its own, so many of them share what
  // one curve may cost while something moves.
  final levels = series.levels?.length ?? 10;
  final budget = stepScale < 1 ? (4 / (levels + 1)).clamp(0.35, 1.0) : 1.0;

  final grid = _sampleGrid(
    ctx: ctx,
    parser: parser,
    parameters: parameters,
    expression: rewritten,
    yAxis: yAxis,
    gridResolutionOverride: series.resolution,
    stepScale: stepScale * budget,
  );

  final sampler = SampledContourSeries(
    series,
    grid,
    levels: series.levels ?? contourLevelsFor(grid.values),
  );

  if (parser.isReady) {
    holder._trackInsert(cache, key, sampler, _gridEntryWeight);
    if (cache.length > holder.maxPerKind) {
      holder._trackEvictOldest(cache, _gridEntryWeight);
    }
    _evictHolderIfOverCap(holder);
  }

  return sampler;
}
