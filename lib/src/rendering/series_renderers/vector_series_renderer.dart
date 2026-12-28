import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../drawing/series_render_helpers.dart';

/// Renders [VectorSeries] as a list of explicit arrows with optional dashes
/// and arrowheads at fixed pixel length.
class VectorSeriesRenderer extends SeriesRenderer {
  // Cached paint — safe to mutate because renderers are singletons
  // and Flutter's render pipeline is single-threaded and synchronous.
  final _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Paints each vector in the series onto [canvas] with its dashed/solid
  /// stroke and an arrowhead of the configured length.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color assignedColor,
  ) {
    if (sampled is! SampledVectorSeries) {
      assert(false, 'VectorSeriesRenderer received invalid series');
      return;
    }

    final series = sampled.source as VectorSeries;
    if (sampled.vectors.isEmpty) return;

    final paint = _paint
      ..color = PlotConstants.applyOpacity(
        assignedColor,
        series.style?.opacity ?? 1.0,
      )
      ..strokeWidth = series.style?.lineWidth ?? ctx.config.theme.lineWidth;

    final dashPattern = series.style?.dashPattern;
    final arrowLen = series.arrowLength;
    // One scratch path reused for every dashed arrow — dashPath returns
    // its own output, so reset() is enough between vectors.
    final scratchPath = Path();

    for (final v in sampled.vectors) {
      if (!v.isDefined) continue;

      final tip = v.tip;
      final originPx = Offset(
        ctx.mapX(v.origin.dx),
        ctx.mapYForAxis(v.origin.dy, series.yAxis),
      );
      final endpointPx = Offset(
        ctx.mapX(tip.dx),
        ctx.mapYForAxis(tip.dy, series.yAxis),
      );

      final deltaPx = endpointPx - originPx;
      if (!deltaPx.dx.isFinite ||
          !deltaPx.dy.isFinite ||
          deltaPx == Offset.zero) {
        continue;
      }

      if (dashPattern != null && dashPattern.isNotEmpty) {
        scratchPath
          ..reset()
          ..moveTo(originPx.dx, originPx.dy)
          ..lineTo(endpointPx.dx, endpointPx.dy);
        strokeWithDash(canvas, scratchPath, paint, dashPattern);
      } else {
        canvas.drawLine(originPx, endpointPx, paint);
      }

      // Head only on arrows long enough to carry one; cap it so a tiny
      // arrow does not sprout a head larger than its own shaft.
      final pixelLength = deltaPx.distance;
      if (arrowLen > 0 && pixelLength > 0.5) {
        final headLen = math.min(arrowLen, pixelLength * 0.3);
        final angle = math.atan2(deltaPx.dy, deltaPx.dx);
        drawArrowhead(canvas, endpointPx, angle, headLen, paint);
      }
    }
  }
}
