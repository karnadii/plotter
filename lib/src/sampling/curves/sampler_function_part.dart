part of 'curve_sampler.dart';

/// Samples a [FunctionSeries] into a stroked curve; uses [holder]'s
/// function-cache and only commits the result once [ExpressionParser.isReady].
/// Degenerate input yields an empty curve with no diagnostic (unlike
/// the batch lane's `rangeDegenerate`): sync callers detect it via
/// empty points.
SampledCurve _sampleFunctionImpl(
  PlotRenderContext ctx,
  FunctionSeries series,
  ExpressionParser parser,
  PlotParameters parameters, {
  required CurveCacheHolder holder,
  double stepScale = 1.0,
  bool buildPois = true,
}) {
  // List plots are expanded by SyncExpressionSampler
  // before reaching here — this entry point handles only the
  // singular form. Runtime throw (not just assert): in release a
  // multi-expression series would silently sample `.first`.
  assert(
    series.expressions.length == 1,
    'CurveSampling.sampleFunction requires series.expressions.first; '
    'expand `expressions` via SyncExpressionSampler first.',
  );
  if (series.expressions.length != 1) {
    throw ArgumentError.value(
      series.expressions.length,
      'series.expressions',
      'sampleFunction handles one expression; expand lists via SyncExpressionSampler first',
    );
  }
  final xRange = ctx.xRange;
  final yRange = ctx.yRangeFor(series.yAxis);
  final canvasWidth = ctx.size.width;
  final canvasHeight = ctx.size.height;
  final expression = rewriteSweepVariable(
    series.expressions.first,
    series.variable,
  );
  final predicate = rewriteNullableSweepVariable(
    series.domainPredicate,
    series.variable,
  );
  parameters = withoutSweep(parameters, series.variable);
  final yAxis = series.yAxis;
  final padding = ctx.config.padding;
  final rightYAxis = ctx.config.rightYAxis;
  final scale = ctx.config.scale;
  final lockAspectRatio = ctx.config.viewport.lockAspectRatio;
  final parserId = identityHashCode(parser);

  // The key holds everything that shapes the curve: two series with the same
  // formula can differ in their condition and bounds, and a parameter may stand
  // in those alone.
  final keyExpression =
      '$expression|dp=$predicate|xMin=${series.xMin}|xMax=${series.xMax}';
  final key = _CacheKey(
    expression: keyExpression,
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
    parameters: _parametersOf(
      [expression, predicate, series.xMin, series.xMax],
      parameters,
      parser,
    ),
    stepScale: stepScale,
    buildPois: buildPois,
  );

  final cache = holder.functionCache;
  final cached = _lookup(cache, key);
  if (cached != null) return cached;

  final sampler = _doSampleFunction(
    ctx,
    series,
    parser,
    xRange,
    yRange,
    parameters,
    stepScale: stepScale,
    buildPois: buildPois,
  );
  // Only cache the curve if the parser has finished any pending
  // async work. Async parsers (e.g. those backed by a precomputed
  // sample buffer) return NaN for unfinished points while a
  // precompute is in flight; caching that curve would trap the
  // painter into re-rendering the same NaN curve from the cache.
  // See `ExpressionParser.isReady`.
  if (parser.isReady) _insert(cache, holder, key, sampler);
  return sampler;
}

/// Refines root/extremum POIs of a function curve to calculator precision
/// using Brent's method / golden-section search on the actual expression.
///
/// Brackets are taken from the neighbouring sampled x values (expanded by
/// one sample on each side), so a POI detected on a coarse grid is still
/// refined against the parser evaluator. Non-finite evaluations and
/// degenerate brackets leave the original POI untouched (fail-soft).
SampledCurve _refineFunctionPois(
  SampledCurve curve,
  FunctionSeries series,
  ExpressionParser parser,
  PlotParameters parameters,
) {
  final interests = curve.pois;
  if (interests.isEmpty) return curve;
  final expression = rewriteSweepVariable(
    series.expressions.first,
    series.variable,
  );
  final numericParameters = parameters.values;
  double f(double x) => _evaluate(parser, expression, x, numericParameters);

  final xs = <double>[
    for (final p in curve.points)
      if (p.valid && p.x.isFinite) p.x,
  ]..sort();
  if (xs.length < 3) return curve;

  final refined = <SampledPoint>[];
  for (final poi in interests) {
    final x0 = poi.x;
    if (!x0.isFinite) {
      refined.add(poi);
      continue;
    }
    // Binary search for the insertion point. The old linear scan cost
    // O(points × interests) per frame — thousands of comparisons per
    // oscillating curve — and dominated interactive pan sampling.
    var lo = 0;
    var hi = xs.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (xs[mid] < x0) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final iLow = lo > 0 ? lo - 1 : 0;
    final iHigh = lo < xs.length ? lo : xs.length - 1;
    if (iHigh <= iLow) {
      refined.add(poi);
      continue;
    }
    var a = xs[iLow];
    var b = xs[iHigh];
    if (iLow > 0) a = xs[iLow - 1];
    if (iHigh + 1 < xs.length) b = xs[iHigh + 1];
    if (!(b > a)) {
      refined.add(poi);
      continue;
    }
    refined.add(_refinePoi(poi, f, a, b));
  }
  return SampledCurve(curve.points, curve.segmentStarts, pois: refined);
}

/// Moves a root or an extremum between [a] and [b] to where [f] really has it.
SampledPoint _refinePoi(
  SampledPoint poi,
  double Function(double x) f,
  double a,
  double b,
) {
  final kind = poi.poiKind;
  final double Function(double y) badness;
  final double x;
  switch (kind) {
    case PoiKind.root:
      badness = (y) => y.abs();
      x = poi_kernel.brentRoot(f, a, b);
    case PoiKind.minimum:
    case PoiKind.maximum:
      final maximize = kind == PoiKind.maximum;
      badness = (y) => maximize ? -y : y;
      x = poi_kernel.goldenSectionExtremum(f, a, b, maximize: maximize).x;
    default:
      return poi;
  }
  final y = f(x);
  // Next to a pole the search can end at the pole itself, far off the curve.
  if (!y.isFinite || badness(y) > badness(poi.y) + (poi.y.abs() + 1) * 1e-3) {
    return poi;
  }
  // The search stops within rounding of the answer. The shortest decimal that
  // does no worse is the answer: 2 instead of 1.9999999998.
  var best = (x: x, y: y);
  final decimals = -(math.log(b - a) / math.ln10).floor();
  for (var d = decimals; d < decimals + 8; d++) {
    final unit = math.pow(10.0, d);
    final short = (x * unit).roundToDouble() / unit;
    if (!short.isFinite || short < a || short > b) continue;
    final shortY = f(short);
    if (!(badness(shortY) <= badness(y))) continue;
    best = (x: short, y: shortY);
    break;
  }
  return SampledPoint(
    x: best.x,
    y: kind == PoiKind.root ? 0 : best.y,
    valid: true,
    poiKind: kind,
  );
}

/// [y] when a point at ([x], [y]) has a place on both axes, and NaN otherwise.
double _representableOr(
  double y,
  double x, {
  required bool logX,
  required bool logY,
}) => y.isFinite && isLogRepresentable(logX: logX, logY: logY, x: x, y: y)
    ? y
    : double.nan;

SampledCurve _doSampleFunction(
  PlotRenderContext ctx,
  FunctionSeries series,
  ExpressionParser parser,
  ViewportRange xRange,
  ViewportRange yRange,
  PlotParameters parameters, {
  double stepScale = 1.0,
  bool buildPois = true,
}) {
  final numericParameters = parameters.values;
  final userXMin = series.xMin != null
      ? _evaluate(parser, series.xMin!, 0.0, numericParameters)
      : double.negativeInfinity;
  final userXMax = series.xMax != null
      ? _evaluate(parser, series.xMax!, 0.0, numericParameters)
      : double.infinity;

  // Log axes sample in geometric space. Overdraw is applied in decades
  // (see resolveWalkDomain): a world-space margin collapses the walk to
  // six decades when zoomed out, which makes curves vanish entirely.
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
  final xMin = domain.lo;
  final xMax = domain.hi;

  final evalRange = xMax - xMin;
  double walkX(double t) =>
      logX ? geometricLerp(xMin, xMax, t) : xMin + t * evalRange;

  final steps = CurveSampling.calculateSteps(
    evalRange,
    ctx.size.width * (1.0 + 2 * PlotConstants.overdrawRatio),
    stepScale: stepScale,
  );
  final expression = rewriteSweepVariable(
    series.expressions.first,
    series.variable,
  );
  final predicate = rewriteNullableSweepVariable(
    series.domainPredicate,
    series.variable,
  );
  List<double> valuesAt(List<double> xs) {
    final ys = _valuesInDomain(
      parser,
      expression,
      predicate,
      xs,
      numericParameters,
    );
    return [
      for (final (i, y) in ys.indexed)
        _representableOr(y, xs[i], logX: logX, logY: logY),
    ];
  }

  final xs = [for (var i = 0; i <= steps; i++) walkX(i / steps)];
  final basePoints = [
    for (final (i, y) in valuesAt(xs).indexed)
      SampledPoint(x: xs[i], y: y, valid: y.isFinite),
  ];

  final finalPoints = <SampledPoint>[];
  // Hard cap on subdivision output so functions with rapid
  // oscillations (e.g. sin(1/x)) can't blow up the segment count.
  // 4x the base sample count is enough headroom for genuine asymptotes
  // without turning a pan into a memory spike. Bail when we hit it.
  final maxSubdivisions = steps * 4;

  void subdivide(SampledPoint p1, SampledPoint p2, int depth) {
    if (depth >= 6) return;
    if (!p1.valid || !p2.valid) return;

    // Midpoint in walk space so refinement stays even on log axes.
    final mx = logX ? geometricLerp(p1.x, p2.x, 0.5) : (p1.x + p2.x) / 2.0;
    final my = valuesAt([mx]).single;
    if (my.isNaN) return;

    final pm = SampledPoint(x: mx, y: my, valid: true);

    final c1x = ctx.mapX(p1.x);
    final c1y = ctx.mapYForAxis(p1.y, series.yAxis);
    final c2x = ctx.mapX(p2.x);
    final c2y = ctx.mapYForAxis(p2.y, series.yAxis);
    final mcx = ctx.mapX(mx);
    final mcy = ctx.mapYForAxis(my, series.yAxis);

    final dist = sample_math.chordDeviation(c1x, c1y, c2x, c2y, mcx, mcy);

    // Slope-mismatch test. The chord-distance check alone
    // misses asymptote spikes that land back on the chord between two
    // samples (the classic case where f(x) rockets up and back down
    // inside one base interval). Detect when the average slope on the
    // left half and right half diverge sharply — that signals an
    // extremum the chord test missed. Shared kernel: hasSlopeMismatch.
    final slopeMismatch = sample_math.hasSlopeMismatch(
      p1.y,
      my,
      p2.y,
      mx - p1.x,
    );

    if (dist > 0.5 || slopeMismatch) {
      if (finalPoints.length >= maxSubdivisions) return;
      subdivide(p1, pm, depth + 1);
      finalPoints.add(pm);
      subdivide(pm, p2, depth + 1);
    }
  }

  for (int i = 0; i < basePoints.length - 1; i++) {
    final p1 = basePoints[i];
    final p2 = basePoints[i + 1];
    finalPoints.add(p1);
    subdivide(p1, p2, 0);
  }
  if (basePoints.isNotEmpty) {
    finalPoints.add(basePoints.last);
  }

  final pieces = _findPieces(
    finalPoints,
    (y) => ctx.mapYForAxis(y, series.yAxis),
    valuesAt,
  );
  final curve = _buildFunctionCurve(ctx: ctx, series: series, pieces: pieces);
  // Brent/golden-section POI refinement re-evaluates the expression many
  // times per POI. Progressive frames skip it entirely — the settled frame
  // 120 ms after motion stops rebuilds the curve with full POI precision.
  if (!buildPois) return curve;
  return _refineFunctionPois(curve, series, parser, parameters);
}
