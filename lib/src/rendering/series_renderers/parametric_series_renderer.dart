import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../core/constants.dart';
import '../../frame/plot_frame.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/curve_path_cache.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../drawing/series_render_helpers.dart';

/// Renders a [ParametricSeries] by walking `t` from
/// `tMin` to `tMax` and stroking the resulting path.
class ParametricSeriesRenderer extends SeriesRenderer {
  final _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledCurveSeries) {
      assert(
        false,
        'ParametricSeriesRenderer received non-SampledCurveSeries: $sampled',
      );
      return;
    }
    final series = sampled.source as ParametricSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final lineWidth = style?.lineWidth ?? ctx.config.theme.lineWidth;
    final dashPattern = style?.dashPattern;

    _paint
      ..strokeWidth = lineWidth
      ..color = PlotConstants.applyOpacity(color, opacity);

    final sampler = sampled.curve;

    if (dashPattern != null && dashPattern.isNotEmpty) {
      drawDashes(
        canvas,
        cachedCurvePath(sampler, ctx, series.yAxis, dashPattern: dashPattern),
        _paint,
      );
    } else {
      canvas.drawPath(cachedCurvePath(sampler, ctx, series.yAxis), _paint);
    }
  }

  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledCurveSeries) return null;
    final series = sampled.source as ParametricSeries;
    return snapSampledCurve(
      canvasPosition: canvasPosition,
      curve: sampled.curve,
      ctx: ctx,
      series: series,
      yAxis: series.yAxis,
    );
  }
}
