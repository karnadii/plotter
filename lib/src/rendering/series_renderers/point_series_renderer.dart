import '../../config/drag_mode.dart';
import '../../core/label_layout_cache.dart';

import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../core/guards.dart';
import '../../core/constants.dart';
import '../../frame/plot_frame.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../drawing/point_shape_painter.dart';

/// Renders [PointSeries] as a single marker at the sampled (x, y) location.
class PointSeriesRenderer extends SeriesRenderer {
  final _paint = Paint()..style = PaintingStyle.fill;

  /// Paints the point marker (circle or configured shape) onto [canvas] at
  /// the sampled math position, skipping NaN coordinates.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledPointSeries) {
      assert(
        false,
        'PointSeriesRenderer received non-SampledPointSeries: $sampled',
      );
      return;
    }
    final series = sampled.source as PointSeries;
    if (!sampled.x.isFinite || !sampled.y.isFinite) return;
    // Log axes cannot show non-positive coordinates — skip instead of
    // parking at the sentinel edge.
    if (!isPlottableOnScales(
      xScale: ctx.config.scale.xScale,
      yScale: ctx.config.scale.yScale,
      x: sampled.x,
      y: sampled.y,
    )) {
      return;
    }

    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    // Shared helper keeps marker sizing identical to data series.
    final dotRadius = defaultPointMarkerRadius(
      pointRadius: style?.pointRadius,
      styleLineWidth: style?.lineWidth,
      fallbackLineWidth: ctx.config.theme.lineWidth,
    );
    // drawCircle asserts on negative radius.
    if (!dotRadius.isFinite || dotRadius <= 0) return;

    _paint.color = PlotConstants.applyOpacity(color, opacity);

    final cx = ctx.mapX(sampled.x);
    final cy = ctx.mapYForAxis(sampled.y, series.yAxis);
    final center = Offset(cx, cy);
    final shape = style?.pointShape;
    if (shape == null) {
      canvas.drawCircle(center, dotRadius, _paint);
    } else {
      drawPointShape(canvas, center, dotRadius, _paint, shape: shape);
    }

    if (!series.showLabel) return;
    final label = ctx.config.localizations.seriesName(series, 0);
    final textPainter = LabelLayoutCache.instance.acquire(
      label,
      ctx.config.textStyle(
        style: ctx.config.theme.tickLabelStyle?.copyWith(color: _paint.color),
        color: _paint.color,
        fontSize: 12,
      ),
    );
    const gap = 6.0;
    final width = textPainter.width;
    final height = textPainter.height;
    final labelOffset = switch (series.labelAnchor) {
      LabelAnchor.above => Offset(cx - width / 2, cy - height - gap),
      LabelAnchor.below => Offset(cx - width / 2, cy + gap),
      LabelAnchor.left => Offset(cx - width - gap, cy - height / 2),
      LabelAnchor.right => Offset(cx + gap, cy - height / 2),
    };
    textPainter.paint(canvas, labelOffset);
  }

  /// Returns the point's own location as the snap target, with the pixel
  /// distance from [canvasPosition], or null when the sampled coords are NaN.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledPointSeries) return null;
    if (!sampled.x.isFinite || !sampled.y.isFinite) return null;
    if (!isPlottableOnScales(
      xScale: ctx.config.scale.xScale,
      yScale: ctx.config.scale.yScale,
      x: sampled.x,
      y: sampled.y,
    )) {
      return null;
    }

    final series = sampled.source as PointSeries;

    final cx = ctx.mapX(sampled.x);
    final cy = ctx.mapYForAxis(sampled.y, series.yAxis);
    final distance = (Offset(cx, cy) - canvasPosition).distance;

    return SnapResult(
      x: sampled.x,
      y: sampled.y,
      pixelDistance: distance,
      series: series,
    );
  }
}
