import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/enums.dart';
import '../../core/guards.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';

/// Strokes a [FrequencyPolygonSeries] as a polyline through bin centers.
///
/// When the series' [FrequencyPolygonSeries.closeAtBaseline] is `true`,
/// the first and last vertices are connected down to
/// [FrequencyPolygonSeries.baseline] to close the distribution (the
/// conventional frequency-polygon shape). The path is split at
/// non-finite or log-unrepresentable vertices, so bad data produces a
/// gap rather than a streak along the plot edge.
class FrequencyPolygonSeriesRenderer extends SeriesRenderer {
  // Cached paint — safe to mutate because renderers are singletons and
  // Flutter's render pipeline is single-threaded and synchronous.
  final _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// Draws the polygon onto [canvas] using the shared [ctx] projection
  /// when supplied. Non-finite / log-unrepresentable vertices are
  /// skipped; an empty (or fully skipped) series draws nothing.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledFrequencyPolygonSeries) {
      assert(
        false,
        'FrequencyPolygonSeriesRenderer received invalid series: $sampled',
      );
      return;
    }
    final series = sampled.source as FrequencyPolygonSeries;
    final points = sampled.points;
    if (points.isEmpty) return;

    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final rawWidth = style?.lineWidth ?? ctx.config.theme.lineWidth;
    final lineWidth = rawWidth.isFinite && rawWidth > 0 ? rawWidth : 1.0;
    final dashPattern = style?.dashPattern;

    // A log Y axis cannot display the baseline when it is non-positive;
    // in that case the closing segments are omitted entirely.
    final baselineY =
        series.closeAtBaseline &&
            series.baseline.isFinite &&
            (ctx.config.scale.yScale != ScaleType.logarithmic ||
                series.baseline > 0)
        ? ctx.mapYForAxis(series.baseline, series.yAxis)
        : null;
    final canClose = baselineY != null && baselineY.isFinite;

    // Map every vertex once, marking gaps at invalid math coordinates.
    // mapX/mapY sanitize NaN to the pad edge, so the guard must run on
    // the math values before projection (same contract as DataSeries).
    final vertices = <Offset?>[];
    for (final point in points) {
      if (!point.x.isFinite ||
          !point.y.isFinite ||
          !isPlottableOnScales(
            xScale: ctx.config.scale.xScale,
            yScale: ctx.config.scale.yScale,
            x: point.x,
            y: point.y,
          )) {
        vertices.add(null);
        continue;
      }
      final cx = ctx.mapX(point.x);
      final cy = ctx.mapYForAxis(point.y, series.yAxis);
      vertices.add(cx.isFinite && cy.isFinite ? Offset(cx, cy) : null);
    }

    final path = Path();
    var drawn = false;
    var index = 0;
    while (index < vertices.length) {
      while (index < vertices.length && vertices[index] == null) {
        index++;
      }
      if (index >= vertices.length) break;
      final start = index;
      while (index < vertices.length && vertices[index] != null) {
        index++;
      }
      final run = vertices.sublist(start, index).cast<Offset>();
      if (run.isEmpty) continue;
      drawn = true;

      final first = run.first;
      final last = run.last;
      if (canClose) {
        path.moveTo(first.dx, baselineY);
        path.lineTo(first.dx, first.dy);
      } else {
        path.moveTo(first.dx, first.dy);
      }
      for (var i = 1; i < run.length; i++) {
        path.lineTo(run[i].dx, run[i].dy);
      }
      if (canClose) path.lineTo(last.dx, baselineY);
    }
    if (!drawn) return;

    _linePaint
      ..color = PlotConstants.applyOpacity(color, opacity)
      ..strokeWidth = lineWidth;

    strokeWithDash(
      canvas,
      path,
      _linePaint,
      dashPattern,
      visible: ctx.dataRect,
    );
  }

  /// Returns the vertex nearest [canvasPosition], or `null` when the
  /// series is empty / no vertex is plottable on the current scales.
  /// Mirrors the render path's finite + log guards so NaN can never win
  /// the nearest-point race.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledFrequencyPolygonSeries) return null;
    final points = sampled.points;
    if (points.isEmpty) return null;
    final series = sampled.source as FrequencyPolygonSeries;

    FrequencyPolygonPoint? closest;
    var minSqDist = double.infinity;
    for (final point in points) {
      if (!point.x.isFinite ||
          !point.y.isFinite ||
          !isPlottableOnScales(
            xScale: ctx.config.scale.xScale,
            yScale: ctx.config.scale.yScale,
            x: point.x,
            y: point.y,
          )) {
        continue;
      }
      final cx = ctx.mapX(point.x);
      final cy = ctx.mapYForAxis(point.y, series.yAxis);
      final dx = cx - canvasPosition.dx;
      final dy = cy - canvasPosition.dy;
      final sqDist = dx * dx + dy * dy;
      if (sqDist < minSqDist) {
        minSqDist = sqDist;
        closest = point;
      }
    }
    if (closest == null) return null;

    return SnapResult(
      x: closest.x,
      y: closest.y,
      pixelDistance: math.sqrt(minSqDist),
      series: series,
    );
  }
}
