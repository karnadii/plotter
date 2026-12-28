// Part of the same library; private helpers stay in scope.
part of 'batch_curve_sampler.dart';

/// Shared insertion kernel for [_refineParametric] and
/// [_refineParametricSync]. Both lanes fetch midpoint batches
/// through their own evaluator (`await` vs direct); everything after
/// — predicate gating, canvas-space chord test, insertion map — runs
/// here, once.
Map<int, _ParametricSample> _parametricInsertions({
  required PlotRenderContext ctx,
  required ParametricSeries series,
  required List<_ParametricSample> current,
  required List<int> indices,
  required List<double> midTs,
  required List<double> xValues,
  required List<double> yValues,
  required List<double>? predicateValues,
}) {
  final insertions = <int, _ParametricSample>{};
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  for (var k = 0; k < indices.length; k++) {
    final i = indices[k];
    final x = k < xValues.length ? xValues[k] : double.nan;
    final y = k < yValues.length ? yValues[k] : double.nan;
    final predicateOk =
        predicateValues == null ||
        (k < predicateValues.length &&
            predicateValues[k].isFinite &&
            predicateValues[k] != 0);
    // Same log gate as the base samples and the polar insertion kernel:
    // a midpoint off a log axis must never be spliced into a segment.
    if (!predicateOk ||
        !x.isFinite ||
        !y.isFinite ||
        !isLogRepresentable(logX: logX, logY: logY, x: x, y: y)) {
      continue;
    }
    final midpoint = (t: midTs[k], x: x, y: y, valid: true);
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

/// Shared midpoint splice for the parametric/polar refiners:
/// interleaves [insertions] into [current] and caps at [maxPoints]
/// keeping the live endpoint.
List<T> _spliceInsertions<T>(
  List<T> current,
  Map<int, T> insertions,
  int maxPoints,
) {
  final next = <T>[];
  for (var i = 0; i < current.length - 1; i++) {
    next.add(current[i]);
    final midpoint = insertions[i];
    if (midpoint != null) next.add(midpoint);
  }
  next.add(current.last);
  return next.length > maxPoints
      ? [...next.take(maxPoints - 1), next.last]
      : next;
}

BatchCurveResult _assembleParametricSamples(
  PlotRenderContext ctx,
  ParametricSeries series,
  List<_ParametricSample> samples,
  PlotFrameDiagnostic? diagnostic,
) {
  final points = <SampledPoint>[];
  final segments = <int>[];
  double? lastCanvasX;
  double? lastCanvasY;
  var lastWasInvalid = true;
  final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
  final logY = ctx.config.scale.yScale == ScaleType.logarithmic;
  for (final sample in samples) {
    final x = sample.x;
    final y = sample.y;
    // Unrepresentable outputs (non-positive on log axes) break the
    // segment instead of collapsing onto the sentinel edge.
    final valid =
        sample.valid && isLogRepresentable(logX: logX, logY: logY, x: x, y: y);
    if (!valid) {
      points.add(SampledPoint.invalid);
      lastCanvasX = null;
      lastCanvasY = null;
      lastWasInvalid = true;
      continue;
    }
    final canvasX = ctx.mapX(x);
    final canvasY = ctx.mapYForAxis(y, series.yAxis);
    final asymptote =
        lastCanvasX != null &&
        lastCanvasY != null &&
        ((canvasX - lastCanvasX).abs() > ctx.size.height * 4 ||
            (canvasY - lastCanvasY).abs() > ctx.size.height * 4);
    if (points.isEmpty || asymptote || lastWasInvalid) {
      segments.add(points.length);
    }
    points.add(SampledPoint(x: x, y: y, valid: true));
    lastCanvasX = canvasX;
    lastCanvasY = canvasY;
    lastWasInvalid = false;
  }
  return BatchCurveResult(
    SampledCurve(points, segments),
    diagnostic: diagnostic,
  );
}
