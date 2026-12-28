import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/guards.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../drawing/point_shape_painter.dart';

/// Renders complex points at `(re, im)` with the standard point styling.
class ComplexPointSeriesRenderer extends SeriesRenderer {
  final _paint = Paint()..style = PaintingStyle.fill;

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledComplexPointSeries) {
      assert(
        false,
        'ComplexPointSeriesRenderer received invalid series: $sampled',
      );
      return;
    }
    final series = sampled.source as ComplexPointSeries;
    final style = series.style;
    final radius = defaultPointMarkerRadius(
      pointRadius: style?.pointRadius,
      styleLineWidth: style?.lineWidth,
      fallbackLineWidth: ctx.config.theme.lineWidth,
    );
    if (!radius.isFinite || radius <= 0) return;

    _paint.color = PlotConstants.applyOpacity(color, style?.opacity ?? 1.0);
    final shape = style?.pointShape;
    for (final p in sampled.points) {
      // `isPlottableOnScales` does not reject NaN; pair it with isFinite
      // so a NaN point never wins the sentinel-edge mapping.
      if (!p.dx.isFinite ||
          !p.dy.isFinite ||
          !isPlottableOnScales(
            xScale: ctx.config.scale.xScale,
            yScale: ctx.config.scale.yScale,
            x: p.dx,
            y: p.dy,
          )) {
        continue; // non-positive math on log axes is unrepresentable
      }
      final center = Offset(
        ctx.mapX(p.dx),
        ctx.mapYForAxis(p.dy, series.yAxis),
      );
      if (shape == null) {
        canvas.drawCircle(center, radius, _paint);
      } else {
        drawPointShape(canvas, center, radius, _paint, shape: shape);
      }
    }
  }

  /// Returns the nearest resolved complex point to [canvasPosition], or null
  /// when no point is plottable. Mirrors the point-series snap behavior.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledComplexPointSeries) return null;
    if (sampled.points.isEmpty) return null;

    final series = sampled.source as ComplexPointSeries;

    Offset? closest;
    var minSqDist = double.infinity;
    for (final p in sampled.points) {
      if (!p.dx.isFinite ||
          !p.dy.isFinite ||
          !isPlottableOnScales(
            xScale: ctx.config.scale.xScale,
            yScale: ctx.config.scale.yScale,
            x: p.dx,
            y: p.dy,
          )) {
        continue;
      }
      final cx = ctx.mapX(p.dx);
      final cy = ctx.mapYForAxis(p.dy, series.yAxis);
      final dx = cx - canvasPosition.dx;
      final dy = cy - canvasPosition.dy;
      final sqDist = dx * dx + dy * dy;
      if (sqDist < minSqDist) {
        minSqDist = sqDist;
        closest = p;
      }
    }

    if (closest == null) return null;
    return SnapResult(
      x: closest.dx,
      y: closest.dy,
      pixelDistance: math.sqrt(minSqDist),
      series: series,
    );
  }
}
