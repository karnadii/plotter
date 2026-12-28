import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../core/guards.dart';
import '../../core/enums.dart';

import '../../core/constants.dart';
import '../../frame/plot_frame.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/curve_path_cache.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../drawing/point_shape_painter.dart';
import '../drawing/series_render_helpers.dart';

/// Renders a [PolarSeries] by walking `theta` from
/// `thetaMin` to `thetaMax` and stroking the resulting loop.
class PolarSeriesRenderer extends SeriesRenderer {
  final _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _pointPaint = Paint()..style = PaintingStyle.fill;

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled.source is! PolarSeries) return;
    final series = sampled.source as PolarSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final lineWidth = style?.lineWidth ?? ctx.config.theme.lineWidth;
    final dashPattern = style?.dashPattern;
    final pointRadius = style?.pointRadius ?? 3.0;

    final resolvedColor = PlotConstants.applyOpacity(color, opacity);

    _linePaint
      ..color = resolvedColor
      ..strokeWidth = lineWidth;

    if (series.rExpressions != null) {
      if (sampled is! SampledCurveSeries) return;
      final sampler = sampled.curve;

      if (dashPattern != null && dashPattern.isNotEmpty) {
        drawDashes(
          canvas,
          cachedCurvePath(sampler, ctx, series.yAxis, dashPattern: dashPattern),
          _linePaint,
        );
      } else {
        canvas.drawPath(
          cachedCurvePath(sampler, ctx, series.yAxis),
          _linePaint,
        );
      }
    } else if (series.points != null && series.points!.isNotEmpty) {
      final path = Path();
      bool first = true;
      // Pre-sampled r(θ) points can straddle a pole; a plain lineTo
      // would streak across the viewport. Match the sampler's
      // asymptote jump threshold and start a fresh subpath instead.
      final jumpThreshold = ctx.size.height * 4;
      double? lastCx;
      double? lastCy;

      _pointPaint.color = resolvedColor;

      for (final p in series.points!) {
        final double theta = p.x;
        final double r = p.y;
        if (!theta.isFinite || !r.isFinite) {
          // Break the segment so a NaN/Inf point neither streaks the
          // path nor draws a marker at a garbage location.
          first = true;
          lastCx = null;
          lastCy = null;
          continue;
        }

        final cartesian = polarToCartesian(theta, r);
        final double x = cartesian.x;
        final double y = cartesian.y;
        // Log axes cannot show non-positive outputs — break instead
        // of parking at the sentinel edge.
        if (!isPlottableOnScales(
          xScale: ctx.config.scale.xScale,
          yScale: ctx.config.scale.yScale,
          x: x,
          y: y,
        )) {
          first = true;
          lastCx = null;
          lastCy = null;
          continue;
        }

        final double cx = ctx.mapX(x);
        final double cy = ctx.mapYForAxis(y, series.yAxis);

        final jumped =
            !first &&
            lastCx != null &&
            lastCy != null &&
            ((cx - lastCx).abs() > jumpThreshold ||
                (cy - lastCy).abs() > jumpThreshold);
        if (first || jumped) {
          path.moveTo(cx, cy);
        } else {
          path.lineTo(cx, cy);
        }
        first = false;
        lastCx = cx;
        lastCy = cy;

        if (pointRadius.isFinite && pointRadius > 0) {
          drawPointShape(
            canvas,
            Offset(cx, cy),
            pointRadius,
            _pointPaint,
            shape: style?.pointShape ?? PointShape.circle,
          );
        }
      }

      if (series.points!.length >= 2) {
        strokeWithDash(
          canvas,
          path,
          _linePaint,
          dashPattern,
          visible: ctx.dataRect,
        );
      }
    }
  }

  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled.source is! PolarSeries) return null;
    final series = sampled.source as PolarSeries;

    if (series.rExpressions != null) {
      if (sampled is! SampledCurveSeries) return null;
      return snapSampledCurve(
        canvasPosition: canvasPosition,
        curve: sampled.curve,
        ctx: ctx,
        series: series,
        yAxis: series.yAxis,
        maxDistance: PlotConstants.maxCurveSnapDistance,
      );
    } else if (series.points != null) {
      double bestDistance = double.infinity;
      double? bestX;
      double? bestY;

      for (final p in series.points!) {
        final double theta = p.x;
        final double r = p.y;
        if (!theta.isFinite || !r.isFinite) continue;

        final cartesian = polarToCartesian(theta, r);
        final double x = cartesian.x;
        final double y = cartesian.y;
        if (!isPlottableOnScales(
          xScale: ctx.config.scale.xScale,
          yScale: ctx.config.scale.yScale,
          x: x,
          y: y,
        )) {
          continue;
        }

        final double cx = ctx.mapX(x);
        final double cy = ctx.mapYForAxis(y, series.yAxis);

        final double distance = (Offset(cx, cy) - canvasPosition).distance;
        if (distance < bestDistance) {
          bestDistance = distance;
          bestX = x;
          bestY = y;
        }
      }

      if (bestDistance < PlotConstants.maxCurveSnapDistance &&
          bestX != null &&
          bestY != null) {
        return SnapResult(
          x: bestX,
          y: bestY,
          pixelDistance: bestDistance,
          series: series,
        );
      }
    }

    return null;
  }
}
