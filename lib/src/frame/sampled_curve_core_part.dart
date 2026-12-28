part of 'sampled_curve.dart';

/// Sampled curve geometry ready for renderers and interaction hit testing.
final class SampledCurve extends Equatable {
  /// Builds a sampled curve from [points], segment break indices, and
  /// (optionally) pre-extracted [pois].
  const SampledCurve(this.points, this.segmentStarts, {this.pois = const []});

  /// Dense sample list in math (world) coordinates.
  final List<SampledPoint> points;

  /// Indices into [points] where each new sub-path begins (discontinuities).
  final List<int> segmentStarts;

  /// Points of interest (roots, extrema, intersections) overlaid on [points].
  final List<SampledPoint> pois;

  @override
  List<Object?> get props => [points, segmentStarts, pois];

  /// Projects [points] into canvas space and returns a stroke [Path],
  /// starting a new sub-path at each index in [segmentStarts].
  Path buildPath(PlotProjection ctx, YAxisSide yAxis) {
    final path = Path();
    int segIdx = 0;
    // The affine fast path avoids repeated guard branches on dense curves.
    final isRightAxis = yAxis == YAxisSide.right;

    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      if (!p.valid) continue;
      final cx = ctx.mapX(p.x);
      final cy = isRightAxis ? ctx.mapYForAxis(p.y, yAxis) : ctx.mapY(p.y);
      if (segIdx < segmentStarts.length && segmentStarts[segIdx] == i) {
        path.moveTo(cx, cy);
        segIdx++;
      } else {
        path.lineTo(cx, cy);
      }
    }

    return path;
  }

  /// Builds a closed fill [Path] from [points] down to [baselineCanvasY],
  /// emitting one closed sub-region per segment defined by [segmentStarts].
  Path buildAreaFillPath(
    PlotProjection ctx,
    YAxisSide yAxis,
    double baselineCanvasY,
  ) {
    final path = Path();
    int currentSegmentIdx = 0;

    for (int i = 0; i < points.length; i++) {
      if (currentSegmentIdx < segmentStarts.length - 1 &&
          i >= segmentStarts[currentSegmentIdx + 1]) {
        _closeSegment(
          path,
          points,
          ctx,
          yAxis,
          segmentStarts[currentSegmentIdx],
          i - 1,
          baselineCanvasY,
        );
        currentSegmentIdx++;
      }
    }

    if (segmentStarts.isNotEmpty) {
      final lastValid = _findLastValidInSegment(
        points,
        segmentStarts[currentSegmentIdx],
      );
      if (lastValid >= 0) {
        _closeSegment(
          path,
          points,
          ctx,
          yAxis,
          segmentStarts[currentSegmentIdx],
          lastValid,
          baselineCanvasY,
        );
      }
    }

    return path;
  }

  void _closeSegment(
    Path path,
    List<SampledPoint> points,
    PlotProjection ctx,
    YAxisSide yAxis,
    int startIdx,
    int endIdx,
    double baselineY,
  ) {
    var started = false;
    // Index where the CURRENT contiguous run began. After an invalid gap the
    // next run closes back to its own start, not to the segment's stale first
    // sample (which would self-intersect the fill).
    var subPathStartIdx = startIdx;
    for (int i = startIdx; i <= endIdx && i < points.length; i++) {
      final p = points[i];
      if (!p.valid) {
        if (started) {
          final prevIdx = _findPrevValid(points, i - 1, subPathStartIdx);
          path.lineTo(ctx.mapX(points[prevIdx].x), baselineY);
          path.lineTo(ctx.mapX(points[subPathStartIdx].x), baselineY);
          path.close();
          started = false;
        }
        continue;
      }
      final cx = ctx.mapX(p.x);
      final cy = ctx.mapYForAxis(p.y, yAxis);
      if (!started) {
        path.moveTo(cx, cy);
        subPathStartIdx = i;
        started = true;
      } else {
        path.lineTo(cx, cy);
      }
    }
    if (started) {
      final last = points[endIdx < points.length ? endIdx : points.length - 1];
      if (last.valid) {
        path.lineTo(ctx.mapX(last.x), baselineY);
        path.lineTo(ctx.mapX(points[subPathStartIdx].x), baselineY);
        path.close();
      }
    }
  }

  int _findPrevValid(List<SampledPoint> points, int from, int minIdx) {
    for (int i = from; i >= minIdx; i--) {
      if (points[i].valid) return i;
    }
    return minIdx;
  }

  int _findLastValidInSegment(List<SampledPoint> points, int startIdx) {
    for (int i = points.length - 1; i >= startIdx; i--) {
      if (points[i].valid) return i;
    }
    return -1;
  }

  /// Central finite-difference slope at [mathX], in
  /// world units. Returns `(dx: ..., dy: ...)` where `dy/dx` is the slope.
  /// The bracket must be two ADJACENT valid samples in the SAME
  /// segment: a slope spanning a segment break or an invalid gap
  /// is a secant across a discontinuity, so those queries return
  /// `null` and the tangent UI skips the frame. No engine call.
  ///
  /// Returns `null` when the curve has no two valid points
  /// bracketing [mathX] — empty curve, single point, [mathX]
  /// outside the sampled x-domain, or the bracket straddles a break.
  /// The slope direction is `(1, dy/dx)` so the painter can step in
  /// world units; if the curve is vertical at the query x the slope is
  /// non-finite and the caller should skip drawing.
  ///
  /// Contract is function-curve (`y = f(x)`) only: on parametric/polar
  /// curves x is not a valid independent variable, so callers (the
  /// tangent painter) restrict to `FunctionSeries` snaps. The painter
  /// enforces that; this method enforces locality.
  ///
  /// No retained sentinel cache here: the adjacency walk
  /// below skips invalid samples and voids secants spanning a segment
  /// break, so stale-sentinel invalidation cannot occur by construction.
  ({double dx, double dy})? derivativeAt(double mathX) {
    final pts = points;
    if (pts.length < 2) return null;
    // Find the first valid sample at or after mathX.
    int? hiIdx;
    for (int i = 0; i < pts.length; i++) {
      final p = pts[i];
      if (!p.valid) continue;
      if (p.x >= mathX) {
        hiIdx = i;
        break;
      }
    }
    if (hiIdx == null) return null;
    // Need a strictly-lower valid sample to form a bracket.
    int? loIdx;
    for (int i = hiIdx - 1; i >= 0; i--) {
      if (pts[i].valid) {
        loIdx = i;
        break;
      }
    }
    if (loIdx == null) return null;
    // Adjacency: anything between the pair (an invalid gap sample)
    // or a segment break between them voids the secant.
    if (hiIdx != loIdx + 1) return null;
    if (segmentStarts.isNotEmpty) {
      var seg = 0;
      for (var k = 0; k < segmentStarts.length; k++) {
        if (segmentStarts[k] <= loIdx) {
          seg = k;
        } else {
          break;
        }
      }
      final end = seg + 1 < segmentStarts.length
          ? segmentStarts[seg + 1]
          : pts.length;
      if (hiIdx >= end) return null;
    }
    final lo = pts[loIdx];
    final hi = pts[hiIdx];
    final dxWorld = hi.x - lo.x;
    if (dxWorld == 0) return null;
    final dyWorld = hi.y - lo.y;
    return (dx: dxWorld, dy: dyWorld);
  }

  /// Returns [buildPath] with [dashPattern] applied. Computes the dashed
  /// geometry directly from the polyline points to avoid expensive metric walks.
  Path buildDashedPath(
    PlotProjection ctx,
    YAxisSide yAxis,
    List<double> dashPattern, {
    double phase = 0,
  }) =>
      _sampledCurveBuildDashedPath(this, ctx, yAxis, dashPattern, phase: phase);

  /// Returns the dash phase needed to keep a function curve anchored at
  /// [anchorX] across viewport translations while scaling cleanly on zoom.
  double dashPhaseForX(PlotProjection ctx, YAxisSide yAxis, double anchorX) =>
      _sampledCurveDashPhaseForX(this, ctx, yAxis, anchorX);

  /// Returns the [SampledPoint] (interest or generic) closest to
  /// [canvasPosition] within [maxDistance] canvas pixels, or `null`.
  SampledPoint? findNearest(
    Offset canvasPosition,
    PlotProjection ctx,
    YAxisSide yAxis, {
    double maxDistance = 20.0,
  }) => _sampledCurveFindNearest(
    this,
    canvasPosition,
    ctx,
    yAxis,
    maxDistance: maxDistance,
  );

  /// Returns the nearest interest point whose canvas distance to
  /// [canvasPosition] is within [maxRadius], or `null` if none.
  SampledPoint? findPoiHit(
    Offset canvasPosition,
    PlotProjection ctx,
    YAxisSide yAxis, {
    double maxRadius = 20.0,
  }) => _sampledCurveFindPoiHit(
    this,
    canvasPosition,
    ctx,
    yAxis,
    maxRadius: maxRadius,
  );
}
