// Part of the same library; private helpers stay in scope.
part of 'batch_curve_sampler.dart';

Future<BatchCurveResult> _sampleParametric({
  required PlotRenderContext ctx,
  required ParametricSeries series,
  required Future<BatchEvaluationResult> Function(
    String expression,
    List<double> values,
  )
  evalBatch,
  int? sampleCount,
}) async {
  Future<BatchEvaluationResult> evaluate(
    String expression,
    List<double> xs,
  ) async {
    return evalBatch(expression, xs);
  }

  final bounds = await Future.wait([
    evaluate(series.tMin, const [0]),
    evaluate(series.tMax, const [0]),
  ]);
  return _buildParametric(
    ctx,
    series,
    bounds,
    (expression, values) => evaluate(expression, values),
    sampleCount: sampleCount,
  );
}

BatchCurveResult _sampleParametricSync({
  required PlotRenderContext ctx,
  required ParametricSeries series,
  required BatchEvaluationResult Function(
    String expression,
    List<double> values,
  )
  evalBatch,
  int? sampleCount,
}) {
  final bounds = [
    evalBatch(series.tMin, const [0]),
    evalBatch(series.tMax, const [0]),
  ];
  return _buildParametricSync(
    ctx,
    series,
    bounds,
    evalBatch,
    sampleCount: sampleCount,
  );
}

Future<BatchCurveResult> _buildParametric(
  PlotRenderContext ctx,
  ParametricSeries series,
  List<BatchEvaluationResult> bounds,
  Future<BatchEvaluationResult> Function(String, List<double>) evalBatch, {
  int? sampleCount,
}) async {
  final tMin = _first(bounds[0]);
  final tMax = _first(bounds[1]);
  PlotFrameDiagnostic? diagnostic = _firstDiagnostic(bounds);
  if (tMin == null ||
      tMax == null ||
      !tMin.isFinite ||
      !tMax.isFinite ||
      tMax <= tMin) {
    return BatchCurveResult(
      SampledCurve(const [], const []),
      diagnostic:
          diagnostic ??
          const PlotFrameDiagnostic(
            cause: PlotFrameFailureCause.rangeDegenerate,
            message: 'parametric range is degenerate',
          ),
    );
  }

  final ts = sampleCount == null
      ? pp_kernel.linspace(
          tMin,
          tMax,
          fn_kernel.calculateSteps(
            tMax - tMin,
            ctx.size.width,
            parameterSpace: true,
          ),
        )
      : pp_kernel.interactiveParametricGrid(tMin, tMax, sampleCount);
  final predicate = series.domainPredicate == null
      ? null
      : await evalBatch(
          rewriteSweepVariable(series.domainPredicate!, series.variable),
          ts,
        );
  diagnostic ??= predicate?.diagnostic;
  final xy = await Future.wait([
    evalBatch(
      rewriteSweepVariable(series.xExpressions.first, series.variable),
      ts,
    ),
    evalBatch(
      rewriteSweepVariable(series.yExpressions.first, series.variable),
      ts,
    ),
  ]);
  diagnostic ??= _firstDiagnostic(xy);
  if (sampleCount != null) {
    final refinement = await _refineParametric(
      ctx: ctx,
      series: series,
      points: _parametricSamples(
        ts,
        xy[0].values,
        xy[1].values,
        predicate?.values,
        ctx: ctx,
      ),
      evalBatch: evalBatch,
      maxPoints: math.min(
        PlotConstants.maxSamplingPoints,
        math.max(sampleCount * 8, sampleCount + 1),
      ),
    );
    return _assembleParametricSamples(
      ctx,
      series,
      refinement.points,
      diagnostic ?? refinement.diagnostic,
    );
  }
  // One settled refinement round-trip over the dense base grid.
  // The cap is raised above the parameter-space base count so
  // multi-cycle sweeps actually refine (the sync lane refines
  // iteratively; see `_refineParameterSpace`).
  final settled = await _refineParametric(
    ctx: ctx,
    series: series,
    points: _parametricSamples(
      ts,
      xy[0].values,
      xy[1].values,
      predicate?.values,
      ctx: ctx,
    ),
    evalBatch: evalBatch,
    maxPoints: PlotConstants.maxParameterSpaceRefinedPoints,
    maxPasses: 1,
  );
  return _assembleParametricSamples(
    ctx,
    series,
    settled.points,
    diagnostic ?? settled.diagnostic,
  );
}

BatchCurveResult _buildParametricSync(
  PlotRenderContext ctx,
  ParametricSeries series,
  List<BatchEvaluationResult> bounds,
  BatchEvaluationResult Function(String, List<double>) evalBatch, {
  int? sampleCount,
}) {
  final tMin = _first(bounds[0]);
  final tMax = _first(bounds[1]);
  PlotFrameDiagnostic? diagnostic = _firstDiagnostic(bounds);
  if (tMin == null ||
      tMax == null ||
      !tMin.isFinite ||
      !tMax.isFinite ||
      tMax <= tMin) {
    return BatchCurveResult(
      SampledCurve(const [], const []),
      diagnostic:
          diagnostic ??
          const PlotFrameDiagnostic(
            cause: PlotFrameFailureCause.rangeDegenerate,
            message: 'parametric range is degenerate',
          ),
    );
  }

  final ts = sampleCount == null
      ? pp_kernel.linspace(
          tMin,
          tMax,
          fn_kernel.calculateSteps(
            tMax - tMin,
            ctx.size.width,
            parameterSpace: true,
          ),
        )
      : pp_kernel.interactiveParametricGrid(tMin, tMax, sampleCount);
  final predicate = series.domainPredicate == null
      ? null
      : evalBatch(
          rewriteSweepVariable(series.domainPredicate!, series.variable),
          ts,
        );
  // Same precedence as the async lane: bounds → predicate → xy.
  diagnostic ??= predicate?.diagnostic;
  final xy = [
    evalBatch(
      rewriteSweepVariable(series.xExpressions.first, series.variable),
      ts,
    ),
    evalBatch(
      rewriteSweepVariable(series.yExpressions.first, series.variable),
      ts,
    ),
  ];
  diagnostic ??= _firstDiagnostic(xy);
  if (sampleCount != null) {
    final refinement = _refineParametricSync(
      ctx: ctx,
      series: series,
      points: _parametricSamples(
        ts,
        xy[0].values,
        xy[1].values,
        predicate?.values,
        ctx: ctx,
      ),
      evalBatch: evalBatch,
      maxPoints: math.min(
        PlotConstants.maxSamplingPoints,
        math.max(sampleCount * 8, sampleCount + 1),
      ),
    );
    return _assembleParametricSamples(
      ctx,
      series,
      refinement.points,
      diagnostic ?? refinement.diagnostic,
    );
  }
  // Settled refinement; see the async lane.
  final settled = _refineParametricSync(
    ctx: ctx,
    series: series,
    points: _parametricSamples(
      ts,
      xy[0].values,
      xy[1].values,
      predicate?.values,
      ctx: ctx,
    ),
    evalBatch: evalBatch,
    maxPoints: PlotConstants.maxParameterSpaceRefinedPoints,
    maxPasses: 1,
  );
  return _assembleParametricSamples(
    ctx,
    series,
    settled.points,
    diagnostic ?? settled.diagnostic,
  );
}

List<_ParametricSample> _parametricSamples(
  List<double> ts,
  List<double> xValues,
  List<double> yValues,
  List<double>? predicateValues, {
  required PlotRenderContext ctx,
}) {
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  return List<_ParametricSample>.generate(ts.length, (i) {
    final x = i < xValues.length ? xValues[i] : double.nan;
    final y = i < yValues.length ? yValues[i] : double.nan;
    final predicateOk =
        predicateValues == null ||
        (i < predicateValues.length &&
            predicateValues[i].isFinite &&
            predicateValues[i] != 0);
    return (
      t: ts[i],
      x: x,
      y: y,
      // Parity with the polar lane: unrepresentable outputs break the
      // segment instead of collapsing onto the log-axis sentinel edge.
      valid:
          predicateOk &&
          x.isFinite &&
          y.isFinite &&
          isLogRepresentable(logX: logX, logY: logY, x: x, y: y),
    );
  });
}

/// Refines interactive parametric samples in canvas space. A fixed number
/// of samples is intentional while a plot is moving, but a fixed budget
/// cannot represent a growing `tMax` sweep: every added loop makes the
/// polyline longer and the corners more visible. Midpoint refinement spends
/// the budget only where the curve deviates from its chord.
Future<_ParametricRefinement> _refineParametric({
  required PlotRenderContext ctx,
  required ParametricSeries series,
  required List<_ParametricSample> points,
  required Future<BatchEvaluationResult> Function(
    String expression,
    List<double> values,
  )
  evalBatch,
  required int maxPoints,
  int maxPasses = 3,
}) async {
  var current = points;
  PlotFrameDiagnostic? diagnostic;
  for (var pass = 0; pass < maxPasses; pass++) {
    if (current.length >= maxPoints) break;
    final indices = <int>[];
    final midTs = <double>[];
    for (var i = 0; i < current.length - 1; i++) {
      if (!current[i].valid || !current[i + 1].valid) continue;
      indices.add(i);
      midTs.add((current[i].t + current[i + 1].t) / 2);
    }
    if (indices.isEmpty) break;

    final results = await Future.wait<BatchEvaluationResult>([
      evalBatch(
        rewriteSweepVariable(series.xExpressions.first, series.variable),
        midTs,
      ),
      evalBatch(
        rewriteSweepVariable(series.yExpressions.first, series.variable),
        midTs,
      ),
      if (series.domainPredicate != null)
        evalBatch(
          rewriteSweepVariable(series.domainPredicate!, series.variable),
          midTs,
        ),
    ]);
    diagnostic ??= _firstDiagnostic(results);
    final xValues = results[0].values;
    final yValues = results[1].values;
    final predicateValues = series.domainPredicate == null
        ? null
        : results[2].values;
    final insertions = _parametricInsertions(
      ctx: ctx,
      series: series,
      current: current,
      indices: indices,
      midTs: midTs,
      xValues: xValues,
      yValues: yValues,
      predicateValues: predicateValues,
    );
    if (insertions.isEmpty) break;
    current = _spliceInsertions(current, insertions, maxPoints);
  }
  return _ParametricRefinement(current, diagnostic);
}

_ParametricRefinement _refineParametricSync({
  required PlotRenderContext ctx,
  required ParametricSeries series,
  required List<_ParametricSample> points,
  required BatchEvaluationResult Function(
    String expression,
    List<double> values,
  )
  evalBatch,
  required int maxPoints,
  int maxPasses = 3,
}) {
  var current = points;
  PlotFrameDiagnostic? diagnostic;
  for (var pass = 0; pass < maxPasses; pass++) {
    if (current.length >= maxPoints) break;
    final indices = <int>[];
    final midTs = <double>[];
    for (var i = 0; i < current.length - 1; i++) {
      if (!current[i].valid || !current[i + 1].valid) continue;
      indices.add(i);
      midTs.add((current[i].t + current[i + 1].t) / 2);
    }
    if (indices.isEmpty) break;

    final results = <BatchEvaluationResult>[
      evalBatch(
        rewriteSweepVariable(series.xExpressions.first, series.variable),
        midTs,
      ),
      evalBatch(
        rewriteSweepVariable(series.yExpressions.first, series.variable),
        midTs,
      ),
      if (series.domainPredicate != null)
        evalBatch(
          rewriteSweepVariable(series.domainPredicate!, series.variable),
          midTs,
        ),
    ];
    diagnostic ??= _firstDiagnostic(results);
    final xValues = results[0].values;
    final yValues = results[1].values;
    final predicateValues = series.domainPredicate == null
        ? null
        : results[2].values;
    final insertions = _parametricInsertions(
      ctx: ctx,
      series: series,
      current: current,
      indices: indices,
      midTs: midTs,
      xValues: xValues,
      yValues: yValues,
      predicateValues: predicateValues,
    );
    if (insertions.isEmpty) break;
    current = _spliceInsertions(current, insertions, maxPoints);
  }
  return _ParametricRefinement(current, diagnostic);
}
