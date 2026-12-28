import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/guards.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';

/// Renders [BarChartSeries] as filled+outlined rectangles anchored at zero.
class BarChartSeriesRenderer extends SeriesRenderer {
  // Cached paints — safe to mutate because renderers are singletons
  // and Flutter's render pipeline is single-threaded and synchronous.
  final _paint = Paint()..style = PaintingStyle.stroke;
  final _fillPaint = Paint()..style = PaintingStyle.fill;

  /// Paints bars from [sampled] onto [canvas], honoring vertical/horizontal
  /// orientation and the series fill+stroke style.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color assignedColor,
  ) {
    if (sampled is! SampledBarChartSeries) {
      assert(false, 'BarChartSeriesRenderer received invalid series');
      return;
    }

    final series = sampled.source as BarChartSeries;
    if (sampled.bars.isEmpty) return;

    final opacity = series.style?.opacity ?? 1.0;

    final paint = _paint
      ..color = PlotConstants.applyOpacity(assignedColor, opacity)
      ..strokeWidth = series.style?.lineWidth ?? ctx.config.theme.lineWidth;

    final fillPaint = _fillPaint
      ..color = PlotConstants.applyOpacity(
        series.style?.fillColor ?? assignedColor,
        (series.style?.fillOpacity ?? 0.4) * opacity,
      );

    final dashPattern = series.style?.dashPattern;
    final halfWidth = series.barWidth / 2.0;

    // Baseline depends only on the axis and is loop-invariant: mapping
    // zero once per frame instead of once per bar.
    final baselineY = ctx.mapYForAxis(0.0, series.yAxis);
    final baselineX = ctx.mapX(0.0);

    // Gate in MATH space: on a log category axis a bar edge that
    // crosses zero maps to the -230 sentinel and streaks to the edge.
    bool plottable(double x, double y) =>
        x.isFinite &&
        y.isFinite &&
        isPlottableOnScales(
          xScale: ctx.config.scale.xScale,
          yScale: ctx.config.scale.yScale,
          x: x,
          y: y,
        );

    for (final bar in sampled.bars) {
      if (!bar.position.isFinite || !bar.length.isFinite) continue;

      if (series.vertical) {
        final lowEdge = bar.position - halfWidth;
        final highEdge = bar.position + halfWidth;
        if (!plottable(lowEdge, 1.0) || !plottable(highEdge, 1.0)) continue;

        final double leftX = ctx.mapX(lowEdge);
        final double rightX = ctx.mapX(highEdge);
        final double topY = ctx.mapYForAxis(bar.length, series.yAxis);

        // Negative lengths extend below the baseline; order the edges
        // so Rect.fromLTRB always gets top <= bottom.
        final boxRect = Rect.fromLTRB(
          leftX,
          math.min(baselineY, topY),
          rightX,
          math.max(baselineY, topY),
        );
        _fillAndStroke(canvas, boxRect, fillPaint, paint, dashPattern);
      } else {
        final lowEdge = bar.position - halfWidth;
        final highEdge = bar.position + halfWidth;
        if (!plottable(1.0, lowEdge) || !plottable(1.0, highEdge)) continue;

        final double topY = ctx.mapYForAxis(highEdge, series.yAxis);
        final double bottomY = ctx.mapYForAxis(lowEdge, series.yAxis);
        final double rightX = ctx.mapX(bar.length);

        final boxRect = Rect.fromLTRB(
          math.min(baselineX, rightX),
          topY,
          math.max(baselineX, rightX),
          bottomY,
        );
        _fillAndStroke(canvas, boxRect, fillPaint, paint, dashPattern);
      }
    }
  }
}

/// Fills [rect] then strokes its outline, honoring [dashPattern].
void _fillAndStroke(
  Canvas canvas,
  Rect rect,
  Paint fillPaint,
  Paint paint,
  List<double>? dashPattern,
) {
  canvas.drawRect(rect, fillPaint);
  if (dashPattern == null || dashPattern.isEmpty) {
    canvas.drawRect(rect, paint);
    return;
  }
  strokeWithDash(canvas, Path()..addRect(rect), paint, dashPattern);
}
