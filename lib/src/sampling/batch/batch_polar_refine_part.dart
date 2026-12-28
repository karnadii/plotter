// Part of the same library; private helpers stay in scope.
part of 'batch_curve_sampler.dart';

/// Refines settled polar samples in canvas space: one batched
/// chord-deviation round-trip, mirroring [_refineParametric]
/// with θ in place of t.
Future<_PolarRefinement> _refinePolar({
  required PlotRenderContext ctx,
  required PolarSeries series,
  required List<_PolarSample> points,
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
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  for (var pass = 0; pass < maxPasses; pass++) {
    if (current.length >= maxPoints) break;
    final indices = <int>[];
    final midThetas = <double>[];
    for (var i = 0; i < current.length - 1; i++) {
      if (!current[i].valid || !current[i + 1].valid) continue;
      indices.add(i);
      midThetas.add((current[i].theta + current[i + 1].theta) / 2);
    }
    if (indices.isEmpty) break;

    final result = await evalBatch(series.rExpressions!.first, midThetas);
    final predicate = series.domainPredicate == null
        ? null
        : await evalBatch(series.domainPredicate!, midThetas);
    diagnostic ??= result.diagnostic ?? predicate?.diagnostic;
    final rValues = result.values;
    final predicateValues = predicate?.values;
    final insertions = _polarInsertions(
      ctx: ctx,
      series: series,
      current: current,
      indices: indices,
      midThetas: midThetas,
      rValues: rValues,
      predicateValues: predicateValues,
      logX: logX,
      logY: logY,
    );
    if (insertions.isEmpty) break;
    current = _spliceInsertions(current, insertions, maxPoints);
  }
  return _PolarRefinement(current, diagnostic);
}

_PolarRefinement _refinePolarSync({
  required PlotRenderContext ctx,
  required PolarSeries series,
  required List<_PolarSample> points,
  required BatchEvaluationResult Function(String, List<double>) evalBatch,
  required int maxPoints,
  int maxPasses = 3,
}) {
  var current = points;
  PlotFrameDiagnostic? diagnostic;
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  for (var pass = 0; pass < maxPasses; pass++) {
    if (current.length >= maxPoints) break;
    final indices = <int>[];
    final midThetas = <double>[];
    for (var i = 0; i < current.length - 1; i++) {
      if (!current[i].valid || !current[i + 1].valid) continue;
      indices.add(i);
      midThetas.add((current[i].theta + current[i + 1].theta) / 2);
    }
    if (indices.isEmpty) break;

    final result = evalBatch(series.rExpressions!.first, midThetas);
    final predicate = series.domainPredicate == null
        ? null
        : evalBatch(series.domainPredicate!, midThetas);
    diagnostic ??= result.diagnostic ?? predicate?.diagnostic;
    final rValues = result.values;
    final predicateValues = predicate?.values;
    final insertions = _polarInsertions(
      ctx: ctx,
      series: series,
      current: current,
      indices: indices,
      midThetas: midThetas,
      rValues: rValues,
      predicateValues: predicateValues,
      logX: logX,
      logY: logY,
    );
    if (insertions.isEmpty) break;
    current = _spliceInsertions(current, insertions, maxPoints);
  }
  return _PolarRefinement(current, diagnostic);
}

/// Shared insertion kernel for [_refinePolar] and [_refinePolarSync].
/// Mirrors [_parametricInsertions] with θ in place of t, plus
/// the polar r→(x, y) projection and log-representability gate.
Map<int, _PolarSample> _polarInsertions({
  required PlotRenderContext ctx,
  required PolarSeries series,
  required List<_PolarSample> current,
  required List<int> indices,
  required List<double> midThetas,
  required List<double> rValues,
  required List<double>? predicateValues,
  required bool logX,
  required bool logY,
}) {
  final insertions = <int, _PolarSample>{};
  for (var k = 0; k < indices.length; k++) {
    final i = indices[k];
    final r = k < rValues.length ? rValues[k] : double.nan;
    final predicateOk =
        predicateValues == null ||
        (k < predicateValues.length &&
            predicateValues[k].isFinite &&
            predicateValues[k] != 0);
    if (!predicateOk || !r.isFinite) continue;
    final mathX = r * math.cos(midThetas[k]);
    final mathY = r * math.sin(midThetas[k]);
    if (!isLogRepresentable(logX: logX, logY: logY, x: mathX, y: mathY)) {
      continue;
    }
    final midpoint = (theta: midThetas[k], x: mathX, y: mathY, valid: true);
    if (sample_math.segmentNeedsRefinement(
      ax: ctx.mapX(current[i].x),
      ay: ctx.mapYForAxis(current[i].y, series.yAxis),
      bx: ctx.mapX(current[i + 1].x),
      by: ctx.mapYForAxis(current[i + 1].y, series.yAxis),
      mx: ctx.mapX(midpoint.x),
      my: ctx.mapYForAxis(midpoint.y, series.yAxis),
      width: ctx.size.width,
      height: ctx.size.height,
    )) {
      insertions[i] = midpoint;
    }
  }
  return insertions;
}

double? _first(BatchEvaluationResult result) =>
    result.values.isEmpty ? null : result.values.first;

PlotFrameDiagnostic? _firstDiagnostic(Iterable<BatchEvaluationResult> results) {
  for (final result in results) {
    if (result.diagnostic != null) return result.diagnostic;
  }
  return null;
}
