import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../series/plot_series.dart';
import '../../series/series_style.dart';
import '../interfaces/series_renderer.dart';
import 'path_utils.dart';
import '../plot_render_context.dart';

// What the renderers of the shapes share.

/// Inclusive parameter interval of a line clipped to a world rectangle.
typedef WorldLineClip = ({double tStart, double tEnd});

/// Clips the parametric line `P(t) = origin + t * direction` to [rect]
/// (a world-space data rectangle), additionally restricting `t` to
/// `[tMin, tMax]` for finite segments and rays.
///
/// Uses the Liang–Barsky algorithm. Returns `null` when the line misses the
/// rectangle entirely. Zero-length directions and degenerate rectangles are
/// handled defensively so bad frames never paint a stray stroke.
WorldLineClip? clipLineToWorldRect(
  Offset origin,
  Offset direction,
  Rect rect, {
  double tMin = double.negativeInfinity,
  double tMax = double.infinity,
}) {
  if (!origin.dx.isFinite ||
      !origin.dy.isFinite ||
      !direction.dx.isFinite ||
      !direction.dy.isFinite) {
    return null;
  }
  if (!rect.left.isFinite ||
      !rect.top.isFinite ||
      !rect.right.isFinite ||
      !rect.bottom.isFinite ||
      rect.width <= 0 ||
      rect.height <= 0) {
    return null;
  }

  var lower = tMin;
  var upper = tMax;

  // Liang–Barsky p/q pairs for x >= left, x <= right, y >= top, y <= bottom.
  final edges = <(double p, double q)>[
    (-direction.dx, origin.dx - rect.left),
    (direction.dx, rect.right - origin.dx),
    (-direction.dy, origin.dy - rect.top),
    (direction.dy, rect.bottom - origin.dy),
  ];
  for (final edge in edges) {
    final p = edge.$1;
    final q = edge.$2;
    if (p == 0) {
      // Parallel to this edge: outside when the inequality fails.
      if (q < 0) return null;
      continue;
    }
    final r = q / p;
    if (p < 0) {
      if (r > lower) lower = r;
    } else if (r < upper) {
      upper = r;
    }
    if (lower > upper) return null;
  }
  if (lower > upper) return null;
  return (tStart: lower, tEnd: upper);
}

/// Maps a straight segment to the canvas: its two ends, or more points where a
/// logarithmic axis bends it. Every canvas point has its world point.
({List<Offset> world, List<Offset> canvas}) mapWorldSegmentToCanvas(
  Offset worldStart,
  Offset worldEnd, {
  required PlotRenderContext ctx,
  required YAxisSide yAxis,
}) {
  if (!worldStart.isFinite || !worldEnd.isFinite) {
    return (world: const [], canvas: const []);
  }
  final run = mapWorldCurve(
    (t) => Offset.lerp(worldStart, worldEnd, t)!,
    ctx: ctx,
    yAxis: yAxis,
    pieces: hasLogAxis(ctx) ? 8 : 1,
  );
  return (world: run.world, canvas: run.canvas);
}

/// Whether straight lines and circles of the data are bent on the canvas.
bool hasLogAxis(PlotRenderContext ctx) =>
    ctx.config.scale.xScale == ScaleType.logarithmic ||
    ctx.config.scale.yScale == ScaleType.logarithmic;

/// Maps the world curve [at], for `t` from 0 to 1, to a canvas polyline.
///
/// The curve starts as [pieces] straight pieces. Wherever one of them would
/// miss the mapped curve by a visible amount it is halved, so a curve is smooth
/// on a logarithmic axis too, where most of it can fall into a tiny part of
/// `t`. On linear axes that only happens when it is [curved] itself.
///
/// A logarithmic axis has no place for zero and negative values. Such points
/// move to a place well outside the visible window, which keeps an outline
/// closed and its fill in the right shape.
MappedRun mapWorldCurve(
  Offset Function(double t) at, {
  required PlotRenderContext ctx,
  required YAxisSide yAxis,
  required int pieces,
  bool closed = false,
  bool curved = false,
}) {
  final scale = ctx.config.scale;
  final yRange = ctx.yRangeFor(yAxis);
  final lowestX = scale.xScale == ScaleType.logarithmic
      ? ctx.xRange.min / 1000
      : double.negativeInfinity;
  final lowestY = scale.yScale == ScaleType.logarithmic
      ? yRange.min / 1000
      : double.negativeInfinity;
  Offset place(double t) {
    final p = at(t);
    return Offset(math.max(p.dx, lowestX), math.max(p.dy, lowestY));
  }

  Offset project(Offset p) => ctx.worldToCanvas(p, yAxis);

  final bends = curved || hasLogAxis(ctx);
  final world = <Offset>[place(0)];
  final canvas = <Offset>[project(world.first)];
  void refine(double from, double to, Offset end, int depth) {
    final start = canvas.last;
    final endOnCanvas = project(end);
    if (bends && depth < 12) {
      final middle = (from + to) / 2;
      final p = place(middle);
      final chord = projectPointOnSegment(project(p), start, endOnCanvas);
      if (chord.distance > 0.2) {
        refine(from, middle, p, depth + 1);
        refine(middle, to, end, depth + 1);
        return;
      }
    }
    world.add(end);
    canvas.add(endOnCanvas);
  }

  for (var i = 0; i < pieces; i++) {
    refine(i / pieces, (i + 1) / pieces, place((i + 1) / pieces), 0);
  }
  return (world: world, canvas: canvas, closed: closed);
}

/// Projects [point] onto the segment [a]–[b] in canvas space.
///
/// Returns the clamped projection parameter [t], the projected [point] on
/// the segment, and its distance to the input. Used by every analytical
/// geometry renderer for exact `snapTo` hits.
({double t, Offset point, double distance}) projectPointOnSegment(
  Offset point,
  Offset a,
  Offset b,
) {
  final dx = b.dx - a.dx;
  final dy = b.dy - a.dy;
  final lengthSq = dx * dx + dy * dy;
  if (lengthSq <= 0) {
    return (t: 0.0, point: a, distance: (point - a).distance);
  }
  var t = ((point.dx - a.dx) * dx + (point.dy - a.dy) * dy) / lengthSq;
  if (!t.isFinite) t = 0;
  t = t.clamp(0.0, 1.0);
  final projected = Offset(a.dx + dx * t, a.dy + dy * t);
  return (t: t, point: projected, distance: (point - projected).distance);
}

/// Finds the closest point on a mapped world polyline to [canvasPosition].
///
/// [worldPoints] and [canvasPoints] must have the same length. The returned
/// world coordinate is the exact analytical interpolation of the closest
/// canvas segment, so snapping stays precise even on log axes.
SnapResult? snapToWorldPolyline({
  required Offset canvasPosition,
  required List<Offset> worldPoints,
  required List<Offset> canvasPoints,
  required PlotSeries series,
}) {
  if (worldPoints.length < 2 || worldPoints.length != canvasPoints.length) {
    return null;
  }
  var bestDistance = double.infinity;
  Offset? bestWorld;
  for (var i = 0; i < canvasPoints.length - 1; i++) {
    final hit = projectPointOnSegment(
      canvasPosition,
      canvasPoints[i],
      canvasPoints[i + 1],
    );
    if (hit.distance < bestDistance) {
      bestDistance = hit.distance;
      final a = worldPoints[i];
      final b = worldPoints[i + 1];
      bestWorld = Offset(
        a.dx + (b.dx - a.dx) * hit.t,
        a.dy + (b.dy - a.dy) * hit.t,
      );
    }
  }
  if (bestWorld == null) return null;
  return SnapResult(
    x: bestWorld.dx,
    y: bestWorld.dy,
    pixelDistance: bestDistance,
    series: series,
  );
}

/// Builds the visible world rectangle in the units of [yAxis].
///
/// Returns `null` for degenerate or non-finite bounds (e.g. a zero-sized
/// canvas), which callers treat as "nothing visible".
Rect? worldRectForContext(PlotRenderContext ctx, YAxisSide yAxis) {
  final x = ctx.xRange;
  final y = ctx.yRangeFor(yAxis);
  if (!x.min.isFinite ||
      !x.max.isFinite ||
      !y.min.isFinite ||
      !y.max.isFinite ||
      x.min >= x.max ||
      y.min >= y.max) {
    return null;
  }
  return Rect.fromLTRB(x.min, y.min, x.max, y.max);
}

/// Wraps [angle] into `(-pi, pi]`.
double wrapAngle(double angle) {
  if (!angle.isFinite) return 0;
  var wrapped = angle % (math.pi * 2);
  if (wrapped > math.pi) wrapped -= math.pi * 2;
  if (wrapped <= -math.pi) wrapped += math.pi * 2;
  return wrapped;
}

/// A contiguous mapped world polyline; [world] and [canvas] always have the
/// same length.
typedef MappedRun = ({List<Offset> world, List<Offset> canvas, bool closed});

/// Maps the straight edges between world [vertices] to one canvas outline.
///
/// A [closed] outline ends where it started.
MappedRun mapWorldPolygon(
  List<Offset> vertices, {
  required PlotRenderContext ctx,
  required YAxisSide yAxis,
  required bool closed,
}) {
  final edges = closed ? vertices.length : vertices.length - 1;
  if (edges < 1 || !vertices.every((v) => v.isFinite)) {
    return (world: const [], canvas: const [], closed: closed);
  }
  return mapWorldCurve(
    (t) {
      final edge = (t * edges).floor().clamp(0, edges - 1);
      return Offset.lerp(
        vertices[edge],
        vertices[(edge + 1) % vertices.length],
        t * edges - edge,
      )!;
    },
    ctx: ctx,
    yAxis: yAxis,
    // On a log axis the halving needs a few points inside every edge.
    pieces: hasLogAxis(ctx) ? 8 * edges : edges,
    closed: closed,
  );
}

/// Builds a path from mapped [runs], closing runs flagged as full circles.
Path pathFromRuns(List<MappedRun> runs) {
  final path = Path();
  for (final run in runs) {
    if (run.canvas.isEmpty) continue;
    path.moveTo(run.canvas.first.dx, run.canvas.first.dy);
    for (var i = 1; i < run.canvas.length; i++) {
      path.lineTo(run.canvas[i].dx, run.canvas[i].dy);
    }
    if (run.closed) path.close();
  }
  return path;
}

/// Paints the outline [path] of a shape and, when [filled], its area. An open
/// outline ends in the arrowheads of its style.
void paintShape(
  Canvas canvas,
  PlotRenderContext ctx,
  Path path, {
  required SeriesStyle? style,
  required Color color,
  required bool filled,
}) {
  final opacity = style?.opacity ?? 1.0;
  if (!opacity.isFinite || opacity <= 0) return;
  canvas.save();
  canvas.clipRect(ctx.dataRect);
  if (filled) {
    canvas.drawPath(
      path,
      Paint()
        ..color = PlotConstants.applyOpacity(
          style?.fillColor ?? color,
          opacity * (style?.fillOpacity ?? 0.2),
        ),
    );
  }
  strokeWithDash(
    canvas,
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = PlotConstants.applyOpacity(color, opacity)
      ..strokeWidth = style?.lineWidth ?? ctx.config.theme.lineWidth,
    style?.dashPattern,
    visible: ctx.dataRect,
  );
  drawArrowheads(
    canvas,
    path,
    PlotConstants.applyOpacity(color, opacity),
    style?.arrows ?? ArrowDirection.none,
  );
  canvas.restore();
}

/// The point of the curve [at], for `t` from 0 to 1, that is closest to
/// [canvasPosition] on the canvas.
///
/// The result is a point of the curve itself and not of a polyline next to it.
SnapResult nearestOnWorldCurve(
  Offset canvasPosition,
  Offset Function(double t) at, {
  required PlotRenderContext ctx,
  required PlotSeries series,
  int pieces = 64,
}) {
  double distanceAt(double t) =>
      (ctx.worldToCanvas(at(t), series.yAxis) - canvasPosition).distanceSquared;

  var best = 0;
  var bestDistance = double.infinity;
  for (var i = 0; i <= pieces; i++) {
    final distance = distanceAt(i / pieces);
    if (distance < bestDistance) {
      best = i;
      bestDistance = distance;
    }
  }
  // Around the best of these points the distance has a single minimum.
  double refine(int index) {
    var from = math.max(0, index - 1) / pieces;
    var to = math.min(pieces, index + 1) / pieces;
    for (var i = 0; i < 60; i++) {
      final a = from + (to - from) / 3;
      final b = to - (to - from) / 3;
      distanceAt(a) < distanceAt(b) ? to = b : from = a;
    }
    final middle = (from + to) / 2;
    return distanceAt(middle) < bestDistance ? middle : index / pieces;
  }

  var t = refine(best);
  // A closed curve goes on behind its start, which is its end as well.
  if (best == 0 && (at(1) - at(0)).distance < 1e-9 * (1 + at(0).distance)) {
    final other = refine(pieces);
    if (distanceAt(other) < distanceAt(t)) t = other;
  }
  final world = at(t);
  return SnapResult(
    x: world.dx,
    y: world.dy,
    pixelDistance: math.sqrt(distanceAt(t)),
    series: series,
  );
}

/// The closest of [hits], or `null` when there is none.
SnapResult? closestOf(Iterable<SnapResult?> hits) {
  SnapResult? best;
  for (final hit in hits) {
    if (hit != null &&
        (best == null || hit.pixelDistance < best.pixelDistance)) {
      best = hit;
    }
  }
  return best;
}
