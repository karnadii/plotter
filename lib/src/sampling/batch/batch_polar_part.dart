// Part of the same library; private helpers stay in scope.
part of 'batch_curve_sampler.dart';

Future<BatchCurveResult> _samplePolar({
  required PlotRenderContext ctx,
  required PolarSeries series,
  required Future<BatchEvaluationResult> Function(String, List<double>)
  evalBatch,
  int? sampleCount,
}) async {
  // Bounds are resolved before the degenerate guard so a
  // parameter-dependent theta range behaves like a numeric one.
  final bounds = await resolvePolarBoundsAsync(
    series,
    evaluate: (expr) async {
      final result = await evalBatch(expr, const [0]);
      return _first(result) ?? double.nan;
    },
  );
  // Mirror the sync lane's degenerate-range guard (samplePolar in
  // curve_sampler.dart). Without it NaN/inverted bounds reach _linspace
  // and feed NaN thetas to the engine instead of an empty frame with a
  // rangeDegenerate diagnostic (which _buildParametric already emits).
  final degenerate = _polarDegenerate(bounds);
  if (degenerate != null) return degenerate;
  final values = pp_kernel.linspace(
    bounds.min,
    bounds.max,
    pp_kernel.polarSampleCount(
      thetaMin: bounds.min,
      thetaMax: bounds.max,
      canvasWidth: ctx.size.width,
      sampleCount: sampleCount,
    ),
  );
  final result = await evalBatch(series.rExpressions!.first, values);
  final predicate = series.domainPredicate == null
      ? null
      : await evalBatch(series.domainPredicate!, values);
  if (sampleCount != null) {
    return _buildPolar(ctx, series, values, result, predicate);
  }
  // Settled refinement over the dense base grid; see the
  // parametric lane for the round-trip policy.
  final base = _polarSamples(ctx, series, values, result, predicate);
  final settled = await _refinePolar(
    ctx: ctx,
    series: series,
    points: base,
    evalBatch: evalBatch,
    maxPoints: PlotConstants.maxParameterSpaceRefinedPoints,
    maxPasses: 1,
  );
  return _assemblePolarSamples(
    ctx,
    series,
    settled.points,
    result.diagnostic ?? predicate?.diagnostic ?? settled.diagnostic,
  );
}

BatchCurveResult _samplePolarSync({
  required PlotRenderContext ctx,
  required PolarSeries series,
  required BatchEvaluationResult Function(String, List<double>) evalBatch,
  int? sampleCount,
}) {
  // See _samplePolar. Resolve expression bounds first (same order
  // as the async lane) so both lanes agree on the theta range.
  final bounds = resolvePolarBoundsSync(
    series,
    evaluate: (expr) => _first(evalBatch(expr, const [0])) ?? double.nan,
  );
  final degenerate = _polarDegenerate(bounds);
  if (degenerate != null) return degenerate;
  final values = pp_kernel.linspace(
    bounds.min,
    bounds.max,
    pp_kernel.polarSampleCount(
      thetaMin: bounds.min,
      thetaMax: bounds.max,
      canvasWidth: ctx.size.width,
      sampleCount: sampleCount,
    ),
  );
  final result = evalBatch(series.rExpressions!.first, values);
  final predicate = series.domainPredicate == null
      ? null
      : evalBatch(series.domainPredicate!, values);
  if (sampleCount != null) {
    return _buildPolar(ctx, series, values, result, predicate);
  }
  // Settled refinement; see the async lane.
  final base = _polarSamples(ctx, series, values, result, predicate);
  final settled = _refinePolarSync(
    ctx: ctx,
    series: series,
    points: base,
    evalBatch: evalBatch,
    maxPoints: PlotConstants.maxParameterSpaceRefinedPoints,
    maxPasses: 1,
  );
  return _assemblePolarSamples(
    ctx,
    series,
    settled.points,
    result.diagnostic ?? predicate?.diagnostic ?? settled.diagnostic,
  );
}

/// Empty frame with a `rangeDegenerate` diagnostic when the polar
/// θ-range is NaN, non-finite, or inverted; `null` when usable.
BatchCurveResult? _polarDegenerate(PolarBounds bounds) {
  if (!isUsablePolarRange(bounds)) {
    return BatchCurveResult(
      SampledCurve(const [], const []),
      diagnostic: const PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.rangeDegenerate,
        message: 'polar range is degenerate',
      ),
    );
  }
  return null;
}

BatchCurveResult _buildPolar(
  PlotRenderContext ctx,
  PolarSeries series,
  List<double> thetas,
  BatchEvaluationResult result,
  BatchEvaluationResult? predicate,
) {
  return _assemblePolarSamples(
    ctx,
    series,
    _polarSamples(ctx, series, thetas, result, predicate),
    result.diagnostic ?? predicate?.diagnostic,
  );
}

/// Expands evaluated radii into cartesian samples. Validity folds in
/// the predicate, finiteness, and log representability — exactly the
/// conditions the old inline `_buildPolar` loop applied.
List<_PolarSample> _polarSamples(
  PlotRenderContext ctx,
  PolarSeries series,
  List<double> thetas,
  BatchEvaluationResult result,
  BatchEvaluationResult? predicate,
) {
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  return List<_PolarSample>.generate(thetas.length, (i) {
    final r = i < result.values.length ? result.values[i] : double.nan;
    final predicateOk =
        predicate == null ||
        (i < predicate.values.length &&
            predicate.values[i].isFinite &&
            predicate.values[i] != 0);
    if (!predicateOk || !r.isFinite) {
      return (theta: thetas[i], x: double.nan, y: double.nan, valid: false);
    }
    final mathX = r * math.cos(thetas[i]);
    final mathY = r * math.sin(thetas[i]);
    return (
      theta: thetas[i],
      x: mathX,
      y: mathY,
      valid: isLogRepresentable(logX: logX, logY: logY, x: mathX, y: mathY),
    );
  });
}

BatchCurveResult _assemblePolarSamples(
  PlotRenderContext ctx,
  PolarSeries series,
  List<_PolarSample> samples,
  PlotFrameDiagnostic? diagnostic,
) {
  final points = <SampledPoint>[];
  final segments = <int>[];
  var lastValid = false;
  double? lastCanvasX;
  double? lastCanvasY;
  // Sync _doSamplePolar breaks on canvas jumps (pole streaks); the
  // batch lane must apply the same policy or adjacent finite samples
  // across a pole connect into one streak.
  final asymptoteThreshold = ctx.size.height * 4;
  for (final sample in samples) {
    if (!sample.valid) {
      points.add(SampledPoint.invalid);
      lastValid = false;
      lastCanvasX = null;
      lastCanvasY = null;
      continue;
    }
    final canvasX = ctx.mapX(sample.x);
    final canvasY = ctx.mapYForAxis(sample.y, series.yAxis);
    final isAsymptote =
        lastCanvasX != null &&
        lastCanvasY != null &&
        ((canvasX - lastCanvasX).abs() > asymptoteThreshold ||
            (canvasY - lastCanvasY).abs() > asymptoteThreshold);
    if (!lastValid || isAsymptote) segments.add(points.length);
    points.add(SampledPoint(x: sample.x, y: sample.y, valid: true));
    lastValid = true;
    lastCanvasX = canvasX;
    lastCanvasY = canvasY;
  }
  return BatchCurveResult(
    SampledCurve(points, segments),
    diagnostic: diagnostic,
  );
}
