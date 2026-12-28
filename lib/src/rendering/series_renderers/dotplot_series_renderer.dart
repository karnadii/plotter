import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/guards.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../drawing/point_shape_painter.dart';

/// Renders a [DotPlotSeries] as a stack of markers above the x axis.
class DotPlotSeriesRenderer extends SeriesRenderer {
  final _paint = Paint()..style = PaintingStyle.fill;

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledDotPlotSeries) {
      assert(false, 'DotPlotSeriesRenderer received invalid series: $sampled');
      return;
    }
    final dots = sampled.dots;
    if (dots.isEmpty) return;

    final series = sampled.source as DotPlotSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final radius = defaultPointMarkerRadius(
      pointRadius: series.radius ?? style?.pointRadius,
      styleLineWidth: style?.lineWidth,
      fallbackLineWidth: ctx.config.theme.lineWidth,
    );
    if (!radius.isFinite || radius <= 0) return;

    _paint.color = PlotConstants.applyOpacity(color, opacity);
    final shape = style?.pointShape;
    final dataRect = ctx.dataRect;

    for (final dot in dots) {
      final value = dot.value;
      final y = dot.stack * series.stackSpacing;
      // Guard BOTH axes: stack level 0 puts y at 0, which is
      // unrepresentable on a log Y axis and would otherwise clamp to
      // the -230 sentinel and streak to the canvas edge.
      if (!value.isFinite ||
          !y.isFinite ||
          !isPlottableOnScales(
            xScale: ctx.config.scale.xScale,
            yScale: ctx.config.scale.yScale,
            x: value,
            y: y,
          )) {
        continue;
      }
      final cx = ctx.mapX(value);
      final cy = ctx.mapYForAxis(y, series.yAxis);
      if (!cx.isFinite || !cy.isFinite) continue;
      // Viewport culling: skip dots whose marker lies wholly outside the
      // plot area (plus one radius of slack for partial markers).
      if (cx < dataRect.left - radius ||
          cx > dataRect.right + radius ||
          cy < dataRect.top - radius ||
          cy > dataRect.bottom + radius) {
        continue;
      }
      final center = Offset(cx, cy);
      if (shape == null) {
        canvas.drawCircle(center, radius, _paint);
      } else {
        drawPointShape(canvas, center, radius, _paint, shape: shape);
      }
    }
  }
}
