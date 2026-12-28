import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/guards.dart';
import '../resolved_config.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../drawing/point_shape_painter.dart';

/// Renders a fitted regression polyline plus optional residual segments.
class RegressionSeriesRenderer extends SeriesRenderer {
  final _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _residualPaint = Paint()..style = PaintingStyle.stroke;
  final _pointPaint = Paint()..style = PaintingStyle.fill;

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledRegressionSeries) {
      assert(
        false,
        'RegressionSeriesRenderer received invalid series: $sampled',
      );
      return;
    }
    final series = sampled.source as RegressionSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final fittedColor = PlotConstants.applyOpacity(color, opacity);
    final rawLineWidth = style?.lineWidth ?? ctx.config.theme.lineWidth;
    final lineWidth = rawLineWidth.isFinite && rawLineWidth > 0
        ? rawLineWidth
        : 1.0;

    if (series.showResiduals) {
      _residualPaint
        ..color = PlotConstants.applyOpacity(color, opacity * 0.35)
        ..strokeWidth = lineWidth;
      final residualPath = Path();
      for (final s in sampled.samples) {
        // Both endpoints must be finite and representable on log axes;
        // non-positive y parks at the sentinel edge and streaks the
        // residual across the plot border instead of gapping it.
        if (!_plottable(ctx.config, s.x, s.observed) ||
            !_plottable(ctx.config, s.x, s.predicted)) {
          continue;
        }
        final cx = ctx.mapX(s.x);
        final cyObserved = ctx.mapYForAxis(s.observed, series.yAxis);
        final cyPredicted = ctx.mapYForAxis(s.predicted, series.yAxis);
        if (!cx.isFinite || !cyObserved.isFinite || !cyPredicted.isFinite) {
          continue;
        }
        residualPath
          ..moveTo(cx, cyObserved)
          ..lineTo(cx, cyPredicted);
      }
      canvas.drawPath(residualPath, _residualPaint);

      final pointRadius = style?.pointRadius ?? (lineWidth * 2.0);
      // Radius wins when set, otherwise it scales with the stroke. Skip
      // the whole dot pass on a non-finite/non-positive radius (drawCircle
      // asserts on negative radii) but still draw the fitted line below.
      if (pointRadius.isFinite && pointRadius > 0) {
        _pointPaint.color = fittedColor;
        final shape = style?.pointShape;
        for (final s in sampled.samples) {
          if (!_plottable(ctx.config, s.x, s.observed)) continue;
          final center = Offset(
            ctx.mapX(s.x),
            ctx.mapYForAxis(s.observed, series.yAxis),
          );
          if (!center.dx.isFinite || !center.dy.isFinite) continue;
          if (shape == null) {
            canvas.drawCircle(center, pointRadius, _pointPaint);
          } else {
            drawPointShape(
              canvas,
              center,
              pointRadius,
              _pointPaint,
              shape: shape,
            );
          }
        }
      }
    }

    if (sampled.fitted.length < 2) return;
    _linePaint
      ..color = fittedColor
      ..strokeWidth = lineWidth;
    final path = Path();
    for (var i = 0; i < sampled.fitted.length; i++) {
      final p = sampled.fitted[i];
      final x = ctx.mapX(p.dx);
      final y = ctx.mapYForAxis(p.dy, series.yAxis);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    strokeWithDash(
      canvas,
      path,
      _linePaint,
      style?.dashPattern,
      visible: ctx.dataRect,
    );
  }

  /// Returns the sampled fitted point nearest [canvasPosition], or null
  /// when the fit is empty. Mirrors `DataSeriesRenderer.snapTo` but
  /// snaps to the fitted polyline and maps y through the series' axis.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledRegressionSeries) return null;
    final fitted = sampled.fitted;
    if (fitted.isEmpty) return null;
    final series = sampled.source as RegressionSeries;

    Offset? closest;
    double minSqDist = double.infinity;
    for (final p in fitted) {
      if (!_plottable(ctx.config, p.dx, p.dy)) continue;
      final cx = ctx.mapX(p.dx);
      final cy = ctx.mapYForAxis(p.dy, series.yAxis);
      if (!cx.isFinite || !cy.isFinite) continue;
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

  /// Whether a math point is finite and representable on the configured
  /// scales — the same render-time gate used by `DataSeriesRenderer`.
  static bool _plottable(ResolvedConfig config, double x, double y) =>
      x.isFinite &&
      y.isFinite &&
      isPlottableOnScales(
        xScale: config.scale.xScale,
        yScale: config.scale.yScale,
        x: x,
        y: y,
      );
}
