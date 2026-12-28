import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/enums.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';

/// Renders [HistogramSeries] as filled+outlined bins anchored at zero.
class HistogramSeriesRenderer extends SeriesRenderer {
  // Cached paints — safe to mutate because renderers are singletons
  // and Flutter's render pipeline is single-threaded and synchronous.
  final _paint = Paint()..style = PaintingStyle.stroke;
  final _fillPaint = Paint()..style = PaintingStyle.fill;

  /// Paints each bin from [sampled] onto [canvas] using its [min, max] extent
  /// and count height, honoring vertical/horizontal orientation.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color assignedColor,
  ) {
    if (sampled is! SampledHistogramSeries) {
      assert(false, 'HistogramSeriesRenderer received invalid series');
      return;
    }

    final series = sampled.source as HistogramSeries;
    if (sampled.bins.isEmpty) return;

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
    final baselineY = ctx.mapYForAxis(0.0, series.yAxis);
    final baselineX = ctx.mapX(0.0);

    for (final bin in sampled.bins) {
      if (!bin.min.isFinite || !bin.max.isFinite || !bin.height.isFinite) {
        continue;
      }

      // Viewport culling in math space. ctx.yRange belongs to the left
      // axis, so skip the Y test for right-axis series.
      if (series.vertical) {
        if (bin.max < ctx.xRange.min || bin.min > ctx.xRange.max) continue;
        if (series.yAxis == YAxisSide.left) {
          final low = math.min(0.0, bin.height);
          final high = math.max(0.0, bin.height);
          if (high < ctx.yRange.min || low > ctx.yRange.max) continue;
        }
      } else {
        if (series.yAxis == YAxisSide.left) {
          if (bin.max < ctx.yRange.min || bin.min > ctx.yRange.max) continue;
        }
        final low = math.min(0.0, bin.height);
        final high = math.max(0.0, bin.height);
        if (high < ctx.xRange.min || low > ctx.xRange.max) continue;
      }

      if (series.vertical) {
        final double leftX = ctx.mapX(bin.min);
        final double rightX = ctx.mapX(bin.max);
        final double topY = ctx.mapYForAxis(bin.height, series.yAxis);

        final boxRect = Rect.fromLTRB(
          leftX,
          math.min(baselineY, topY),
          rightX,
          math.max(baselineY, topY),
        );
        _fillAndStroke(canvas, boxRect, fillPaint, paint, dashPattern);
      } else {
        final double topY = ctx.mapYForAxis(bin.max, series.yAxis);
        final double bottomY = ctx.mapYForAxis(bin.min, series.yAxis);
        final double rightX = ctx.mapX(bin.height);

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
