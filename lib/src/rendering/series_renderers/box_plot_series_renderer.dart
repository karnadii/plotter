import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/guards.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';

/// Renders [BoxPlotSeries] boxes with whiskers, median line, and outlier dots.
class BoxPlotSeriesRenderer extends SeriesRenderer {
  // Cached paints — safe to mutate because renderers are singletons
  // and Flutter's render pipeline is single-threaded and synchronous.
  final _paint = Paint()..style = PaintingStyle.stroke;
  final _fillPaint = Paint()..style = PaintingStyle.fill;

  /// Paints each box (Q1–Q3 rectangle, median line, min/max whiskers+caps,
  /// and outliers) from [sampled] onto [canvas].
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color assignedColor,
  ) {
    if (sampled is! SampledBoxPlotSeries) {
      assert(false, 'BoxPlotSeriesRenderer received invalid series');
      return;
    }

    final series = sampled.source as BoxPlotSeries;
    if (sampled.boxes.isEmpty) return;

    final opacity = series.style?.opacity ?? 1.0;

    final paint = _paint
      ..color = PlotConstants.applyOpacity(assignedColor, opacity)
      ..strokeWidth = series.style?.lineWidth ?? ctx.config.theme.lineWidth;

    final fillPaint = _fillPaint
      ..color = PlotConstants.applyOpacity(
        series.style?.fillColor ?? assignedColor,
        (series.style?.fillOpacity ?? 0.2) * opacity,
      );

    final dashPattern = series.style?.dashPattern;
    final halfWidth = series.boxWidth / 2.0;

    // Outlier radius honors style.pointRadius (default 3.0 keeps
    // the existing look); hollow rings stay the convention. Mirrors
    // the data renderer's finite/positive guard.
    final outlierRadius = series.style?.pointRadius ?? 3.0;
    final showOutliers = outlierRadius.isFinite && outlierRadius > 0;

    // Gate in MATH space: mapX/mapY sanitize non-positive log values to
    // a sentinel pixel, so checking mapped coordinates would never see
    // the gap — the box would streak to the canvas edge instead.
    // A vertical box is the point (position, value); a horizontal box
    // swaps the two axes. `1.0` is a safe stand-in for the unused axis.
    bool plottable(double x, double y) =>
        x.isFinite &&
        y.isFinite &&
        isPlottableOnScales(
          xScale: ctx.config.scale.xScale,
          yScale: ctx.config.scale.yScale,
          x: x,
          y: y,
        );

    bool valuePlottable(double position, double value) => series.vertical
        ? plottable(position, value)
        : plottable(value, position);

    for (final box in sampled.boxes) {
      final position = box.position;
      // The categorical extent must also be representable on a log
      // category axis (position ± width can straddle zero).
      final edgesPlottable = series.vertical
          ? plottable(position - halfWidth, 1.0) &&
                plottable(position + halfWidth, 1.0)
          : plottable(1.0, position - halfWidth) &&
                plottable(1.0, position + halfWidth);
      if (!edgesPlottable ||
          !valuePlottable(position, box.min) ||
          !valuePlottable(position, box.q1) ||
          !valuePlottable(position, box.median) ||
          !valuePlottable(position, box.q3) ||
          !valuePlottable(position, box.max)) {
        continue;
      }

      if (series.vertical) {
        final double centerX = ctx.mapX(position);
        final double leftX = ctx.mapX(position - halfWidth);
        final double rightX = ctx.mapX(position + halfWidth);

        final double minPx = ctx.mapYForAxis(box.min, series.yAxis);
        final double q1Px = ctx.mapYForAxis(box.q1, series.yAxis);
        final double medianPx = ctx.mapYForAxis(box.median, series.yAxis);
        final double q3Px = ctx.mapYForAxis(box.q3, series.yAxis);
        final double maxPx = ctx.mapYForAxis(box.max, series.yAxis);

        // draw box (top is smaller Y)
        final boxRect = Rect.fromLTRB(leftX, q3Px, rightX, q1Px);
        canvas.drawRect(boxRect, fillPaint);

        final outline = Path()
          ..addRect(boxRect)
          // median line
          ..moveTo(leftX, medianPx)
          ..lineTo(rightX, medianPx)
          // whiskers
          ..moveTo(centerX, q1Px)
          ..lineTo(centerX, minPx)
          ..moveTo(centerX, q3Px)
          ..lineTo(centerX, maxPx)
          // whisker caps
          ..moveTo(leftX, minPx)
          ..lineTo(rightX, minPx)
          ..moveTo(leftX, maxPx)
          ..lineTo(rightX, maxPx);
        strokeWithDash(canvas, outline, paint, dashPattern);

        if (showOutliers) {
          for (final outlier in box.outliers) {
            // Test the RAW value: mapped coordinates are always finite.
            if (!valuePlottable(position, outlier)) continue;
            canvas.drawCircle(
              Offset(centerX, ctx.mapYForAxis(outlier, series.yAxis)),
              outlierRadius,
              paint,
            );
          }
        }
      } else {
        final double centerY = ctx.mapYForAxis(position, series.yAxis);
        // Y axis is flipped; width represents size along Y here.
        final double topY = ctx.mapYForAxis(position + halfWidth, series.yAxis);
        final double bottomY = ctx.mapYForAxis(
          position - halfWidth,
          series.yAxis,
        );

        final double minPx = ctx.mapX(box.min);
        final double q1Px = ctx.mapX(box.q1);
        final double medianPx = ctx.mapX(box.median);
        final double q3Px = ctx.mapX(box.q3);
        final double maxPx = ctx.mapX(box.max);

        final boxRect = Rect.fromLTRB(q1Px, topY, q3Px, bottomY);
        canvas.drawRect(boxRect, fillPaint);

        final outline = Path()
          ..addRect(boxRect)
          // median line
          ..moveTo(medianPx, topY)
          ..lineTo(medianPx, bottomY)
          // whiskers
          ..moveTo(q1Px, centerY)
          ..lineTo(minPx, centerY)
          ..moveTo(q3Px, centerY)
          ..lineTo(maxPx, centerY)
          // whisker caps
          ..moveTo(minPx, topY)
          ..lineTo(minPx, bottomY)
          ..moveTo(maxPx, topY)
          ..lineTo(maxPx, bottomY);
        strokeWithDash(canvas, outline, paint, dashPattern);

        if (showOutliers) {
          for (final outlier in box.outliers) {
            if (!valuePlottable(position, outlier)) continue;
            canvas.drawCircle(
              Offset(ctx.mapX(outlier), centerY),
              outlierRadius,
              paint,
            );
          }
        }
      }
    }
  }
}
