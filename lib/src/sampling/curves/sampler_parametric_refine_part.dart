part of 'curve_sampler.dart';

/// Densifies uniform parameter-space samples in screen space so a
/// zoomed-in stretch of a parametric/polar curve stays smooth instead
/// of collapsing into long straight chords. The base sampler uses a
/// fixed point count for the whole t/θ range, so at 20× zoom only a
/// handful of samples land on-canvas; this pass inserts midpoints only
/// where the projected geometry needs them and only near the canvas,
/// bounded by [PlotConstants.maxParameterSpaceRefinedPoints].
///
/// [pointsAt] works out a whole column of midpoints at once and marks points
/// outside the domain as invalid, so that a refined point never bridges a gap.
({
  List<SampledPoint> points,
  Float64List canvasX,
  Float64List canvasY,
  List<int> segmentStarts,
})
_refineParameterSpace({
  required PlotRenderContext ctx,
  required List<double> parameters,
  required List<SampledPoint> base,
  required List<SampledPoint> Function(List<double> ts) pointsAt,
  required YAxisSide yAxis,
  required double asymptoteThreshold,
  int maxPasses = 10,
}) {
  if (base.length < 2 || maxPasses <= 0) {
    // Progressive frames deliberately skip densification: the settled frame
    // that follows motion restores the fully refined curve. When every point
    // is valid and no world-space jump looks like an asymptote, the whole
    // curve is one stroke — skip both the canvas projection and the
    // segment-start scan, which are otherwise the largest per-curve cost.
    var needsScan = false;
    final xJump = ctx.xRange.range.abs() * 4;
    final yJump = ctx.yRangeFor(yAxis).range.abs() * 4;
    for (var i = 0; i < base.length; i++) {
      if (!base[i].valid) {
        needsScan = true;
        break;
      }
      if (i > 0 &&
          ((base[i].x - base[i - 1].x).abs() > xJump ||
              (base[i].y - base[i - 1].y).abs() > yJump)) {
        needsScan = true;
        break;
      }
    }
    if (!needsScan) {
      return (
        points: base,
        canvasX: Float64List(0),
        canvasY: Float64List(0),
        segmentStarts: base.isEmpty ? const <int>[] : const <int>[0],
      );
    }
    final projectedX = Float64List(base.length);
    final projectedY = Float64List(base.length);
    for (var i = 0; i < base.length; i++) {
      projectedX[i] = ctx.mapX(base[i].x);
      projectedY[i] = ctx.mapYForAxis(base[i].y, yAxis);
    }
    return (
      points: base,
      canvasX: projectedX,
      canvasY: projectedY,
      segmentStarts: _refinedSegmentStarts(
        base,
        projectedX,
        projectedY,
        asymptoteThreshold,
      ),
    );
  }
  var currentT = parameters;
  var current = base;
  var canvasX = Float64List(current.length);
  var canvasY = Float64List(current.length);
  for (var i = 0; i < current.length; i++) {
    canvasX[i] = ctx.mapX(current[i].x);
    canvasY[i] = ctx.mapYForAxis(current[i].y, yAxis);
  }

  // A quadratic through three consecutive samples deviates from the chord
  // at its midpoint by exactly |p[i+1] - 2*p[i] + p[i-1]| / 8. Dense
  // analytic sweeps are locally quadratic to leading order, so when every
  // second difference is comfortably below 8 * the refinement threshold no
  // midpoint can possibly trigger an insertion. This is a rigorous bound
  // for the dominant error term (not a sample-count tweak): it lets a fully
  // resolved animated curve skip the entire midpoint-evaluation pass.
  // Invalid points, asymptotes and non-finite projections always disable
  // the shortcut so gaps stay gaps.
  const refineThresholdPx = 0.75; // matches segmentNeedsRefinement default
  const safety = 0.9;
  final boundSq =
      (8 * refineThresholdPx * safety) * (8 * refineThresholdPx * safety);
  var maxSecondDiffSq = 0.0;
  var boundHolds = true;
  for (var i = 1; i + 1 < current.length; i++) {
    if (!current[i - 1].valid || !current[i].valid || !current[i + 1].valid) {
      boundHolds = false;
      break;
    }
    final dx = canvasX[i + 1] - 2 * canvasX[i] + canvasX[i - 1];
    final dy = canvasY[i + 1] - 2 * canvasY[i] + canvasY[i - 1];
    final dSq = dx * dx + dy * dy;
    if (!dSq.isFinite) {
      boundHolds = false;
      break;
    }
    if (dSq > maxSecondDiffSq) maxSecondDiffSq = dSq;
  }
  if (boundHolds && maxSecondDiffSq < boundSq) {
    return (
      points: current,
      canvasX: canvasX,
      canvasY: canvasY,
      segmentStarts: _refinedSegmentStarts(
        current,
        canvasX,
        canvasY,
        asymptoteThreshold,
      ),
    );
  }

  for (var pass = 0; pass < maxPasses; pass++) {
    if (current.length >= PlotConstants.maxParameterSpaceRefinedPoints) {
      break;
    }

    // Cheap screen-space pre-filter using the cached projection.
    // Only segments with two valid endpoints, on-canvas bounds and no
    // asymptote get a midpoint evaluated.
    final candidates = <int>[];
    final candidateTs = <double>[];
    for (var i = 0; i + 1 < current.length; i++) {
      if (!current[i].valid || !current[i + 1].valid) continue;
      final ax = canvasX[i];
      final ay = canvasY[i];
      final bx = canvasX[i + 1];
      final by = canvasY[i + 1];
      if (!ax.isFinite || !ay.isFinite || !bx.isFinite || !by.isFinite) {
        continue;
      }
      // Never refine across an asymptote — the renderer breaks the path
      // there, so a midpoint would draw a segment that should be a gap.
      if ((bx - ax).abs() > asymptoteThreshold ||
          (by - ay).abs() > asymptoteThreshold) {
        continue;
      }
      candidates.add(i);
      candidateTs.add((currentT[i] + currentT[i + 1]) / 2);
    }
    if (candidates.isEmpty) break;

    // One batched evaluation for all surviving midpoints.
    final mids = pointsAt(candidateTs);

    // Collect insertions first. A well-resolved animated sweep
    // inserts nothing, so the entire point/projection arrays are left
    // untouched instead of being copied once per pass.
    final insertAfter = <int>[];
    final insertT = <double>[];
    final insertX = <double>[];
    final insertY = <double>[];
    final insertCanvasX = <double>[];
    final insertCanvasY = <double>[];
    for (var c = 0; c < candidates.length; c++) {
      final i = candidates[c];
      final m = mids[c];
      if (!m.valid) continue;
      final mx = ctx.mapX(m.x);
      final my = ctx.mapYForAxis(m.y, yAxis);
      if (!mx.isFinite || !my.isFinite) continue;
      if (!sample_math.segmentNeedsRefinement(
        ax: canvasX[i],
        ay: canvasY[i],
        bx: canvasX[i + 1],
        by: canvasY[i + 1],
        mx: mx,
        my: my,
        width: ctx.size.width,
        height: ctx.size.height,
      )) {
        continue;
      }
      if (current.length + insertAfter.length >=
          PlotConstants.maxParameterSpaceRefinedPoints) {
        continue;
      }
      insertAfter.add(i);
      insertT.add(candidateTs[c]);
      insertX.add(m.x);
      insertY.add(m.y);
      insertCanvasX.add(mx);
      insertCanvasY.add(my);
    }
    if (insertAfter.isEmpty) break;

    // Merge the insertions into one ordered rebuild.
    final nextT = <double>[];
    final next = <SampledPoint>[];
    final nextCanvasX = Float64List(current.length + insertAfter.length);
    final nextCanvasY = Float64List(current.length + insertAfter.length);
    var insertion = 0;
    var out = 0;
    for (var i = 0; i < current.length; i++) {
      nextT.add(currentT[i]);
      next.add(current[i]);
      nextCanvasX[out] = canvasX[i];
      nextCanvasY[out] = canvasY[i];
      out++;
      if (insertion < insertAfter.length && insertAfter[insertion] == i) {
        nextT.add(insertT[insertion]);
        next.add(
          SampledPoint(
            x: insertX[insertion],
            y: insertY[insertion],
            valid: true,
          ),
        );
        nextCanvasX[out] = insertCanvasX[insertion];
        nextCanvasY[out] = insertCanvasY[insertion];
        out++;
        insertion++;
      }
    }
    currentT = nextT;
    current = next;
    canvasX = Float64List.sublistView(nextCanvasX, 0, next.length);
    canvasY = Float64List.sublistView(nextCanvasY, 0, next.length);
  }
  return (
    points: current,
    canvasX: canvasX,
    canvasY: canvasY,
    segmentStarts: _refinedSegmentStarts(
      current,
      canvasX,
      canvasY,
      asymptoteThreshold,
    ),
  );
}

/// Rebuilds segment starts after refinement, preserving the base
/// sampler's asymptote / invalid-point break policy.
List<int> _refinedSegmentStarts(
  List<SampledPoint> points,
  Float64List canvasX,
  Float64List canvasY,
  double asymptoteThreshold,
) {
  final starts = <int>[];
  double? lastX;
  double? lastY;
  var lastWasInvalid = true;
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    if (!p.valid) {
      lastX = null;
      lastY = null;
      lastWasInvalid = true;
      continue;
    }
    final x = canvasX[i];
    final y = canvasY[i];
    final isAsymptote =
        lastX != null &&
        lastY != null &&
        ((x - lastX).abs() > asymptoteThreshold ||
            (y - lastY).abs() > asymptoteThreshold);
    if (starts.isEmpty || isAsymptote || lastWasInvalid) starts.add(i);
    lastX = x;
    lastY = y;
    lastWasInvalid = false;
  }
  return starts;
}

/// How often [_refineParameterSpace] may halve a segment: fully when settled,
/// and as much as an animated frame can afford otherwise.
int _refinementPasses(double stepScale) => stepScale == 1.0
    ? 10
    : stepScale >= PlotConstants.interactiveStepScale
    ? PlotConstants.interactiveRefinementPasses
    : 0;
