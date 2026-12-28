import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../core/guards.dart';
import '../../frame/plot_frame.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../drawing/dense_line.dart';
import '../drawing/point_shape_painter.dart';
import '../../core/constants.dart';
import '../../core/enums.dart';
import '../drawing/path_utils.dart';

/// Renders [DataSeries] as optional polygon fill, polyline, and point markers.
class DataSeriesRenderer extends SeriesRenderer {
  final _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  final _fillPaint = Paint()..style = PaintingStyle.fill;
  final _pointPaint = Paint()..style = PaintingStyle.fill;

  /// Paints the sampled data points onto [canvas] as fill (if enabled),
  /// connecting lines (if enabled), and/or markers (if enabled).
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledDataSeries) return;

    final series = sampled.source as DataSeries;
    final data = sampled.data;
    if (data.isEmpty) return;

    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final lineWidth = style?.lineWidth ?? ctx.config.theme.lineWidth;
    final baseColor = PlotConstants.applyOpacity(color, opacity);

    // Map all math points to canvas points, breaking the path at
    // non-finite MATH coordinates. (mapX/mapY sanitize NaN to the pad
    // edge, so checking canvas coords would never see the gap and the
    // streak would park at the plot corner.) The path is always the OPEN
    // polyline; fill/close are applied to copies so `closed` stays
    // independent of `filled` and arrowheads see the true end tangent.
    final needsLine = series.showLines || series.filled;
    final area = ctx.dataRect;
    final isDense = data.length > 2 * area.width;
    final isDashed = style?.dashPattern?.isNotEmpty ?? false;
    // Dashes are counted from the start of the line, so it has to keep its
    // length while it moves over the edge.
    final dense = isDense && needsLine
        ? DenseLineBuilder(
            left: isDashed ? double.negativeInfinity : area.left - lineWidth,
            right: isDashed ? double.infinity : area.right + lineWidth,
          )
        : null;
    final path = dense?.path ?? Path();
    // pointRadius wins when set; otherwise derive from lineWidth so
    // the marker scales with the stroke (shared with point series).
    final pointRadius = defaultPointMarkerRadius(
      pointRadius: style?.pointRadius,
      styleLineWidth: style?.lineWidth,
      fallbackLineWidth: ctx.config.theme.lineWidth,
    );
    // A radius that is no number or negative would crash the engine.
    final showPoints =
        series.showPoints && pointRadius.isFinite && pointRadius > 0;
    // The corners of a square or a star reach further than its radius.
    final near = area.inflate(pointRadius * 2);
    final markers = Float32List(showPoints ? data.length * 2 : 0);
    var markerCount = 0;
    var validCount = 0;
    var penDown = false;
    var hadGap = false;
    void lift() {
      dense?.endPiece();
      penDown = false;
      hadGap = true;
    }

    for (final pt in data) {
      // Non-positive math on log axes is unrepresentable — gap it
      // instead of parking at the sentinel edge (mapX/mapY sanitize
      // NaN there, so canvas-space checks would never see it).
      if (!pt.dx.isFinite ||
          !pt.dy.isFinite ||
          !isPlottableOnScales(
            xScale: ctx.config.scale.xScale,
            yScale: ctx.config.scale.yScale,
            x: pt.dx,
            y: pt.dy,
          )) {
        lift();
        continue;
      }
      final cx = ctx.mapX(pt.dx);
      final cy = ctx.mapYForAxis(pt.dy, series.yAxis);
      if (!cx.isFinite || !cy.isFinite) {
        lift();
        continue;
      }
      validCount++;
      if (showPoints &&
          cx > near.left &&
          cx < near.right &&
          cy > near.top &&
          cy < near.bottom) {
        markers[markerCount++] = cx;
        markers[markerCount++] = cy;
      }
      if (!needsLine) continue;
      if (dense != null) {
        dense.add(cx, cy);
      } else if (!penDown) {
        path.moveTo(cx, cy);
        penDown = true;
      } else {
        path.lineTo(cx, cy);
      }
    }
    dense?.endPiece();
    // A gap terminates the polygon: close()/fill would bridge last→first
    // across missing data and fill over the hole.
    if (series.filled && !hadGap && validCount >= 3) {
      // Fill uses its own closed copy — closing the shared path would also
      // close the stroked outline and draw a spurious last→first segment.
      final fillPath = Path()
        ..addPath(path, Offset.zero)
        ..close();
      _fillPaint.color = PlotConstants.applyOpacity(
        style?.fillColor ?? color,
        opacity * (style?.fillOpacity ?? 0.2),
      );
      canvas.drawPath(fillPath, _fillPaint);
    }

    if (series.showLines && validCount >= 2) {
      _linePaint
        ..color = baseColor
        ..strokeWidth = lineWidth;
      // Only `closed` closes the stroked path; `filled` never does.
      final strokePath = series.closed && !hadGap
          ? (Path()
              ..addPath(path, Offset.zero)
              ..close())
          : path;
      strokeWithDash(
        canvas,
        strokePath,
        _linePaint,
        style?.dashPattern,
        visible: ctx.dataRect,
      );
      // Arrowheads come from the OPEN polyline (correct end tangent) and
      // are meaningless on a closed outline. drawArrowheads derives its
      // own filled paint so the heads are solid, not hollow strokes.
      final arrows = style?.arrows ?? ArrowDirection.none;
      if (!series.closed && arrows != ArrowDirection.none) {
        drawArrowheads(canvas, path, baseColor, arrows);
      }
    }

    if (markerCount == 0) return;
    _pointPaint.color = baseColor;
    final shown = Float32List.sublistView(markers, 0, markerCount);
    final shape = style?.pointShape;
    if (shape == null || shape == PointShape.circle) {
      drawDots(canvas, shown, pointRadius, _pointPaint);
      return;
    }
    for (var i = 0; i < markerCount; i += 2) {
      drawPointShape(
        canvas,
        Offset(shown[i], shown[i + 1]),
        pointRadius,
        _pointPaint,
        shape: shape,
      );
    }
  }

  /// Returns the sampled data point nearest [canvasPosition], or null if the
  /// series is empty.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledDataSeries) return null;
    final data = sampled.data;
    if (data.isEmpty) return null;

    final series = sampled.source as DataSeries;

    Offset? closestMathPoint;
    double minSqDist = double.infinity;

    for (final pt in data) {
      // Mirror the render path: non-finite math or non-positive math on
      // log axes parks at the sentinel edge — skip before measuring
      // distance so NaN never wins the nearest-point race.
      if (!pt.dx.isFinite ||
          !pt.dy.isFinite ||
          !isPlottableOnScales(
            xScale: ctx.config.scale.xScale,
            yScale: ctx.config.scale.yScale,
            x: pt.dx,
            y: pt.dy,
          )) {
        continue;
      }
      final cx = ctx.mapX(pt.dx);
      final cy = ctx.mapYForAxis(pt.dy, series.yAxis);
      final dx = cx - canvasPosition.dx;
      final dy = cy - canvasPosition.dy;
      final sqDist = dx * dx + dy * dy;

      if (sqDist < minSqDist) {
        minSqDist = sqDist;
        closestMathPoint = pt;
      }
    }

    if (closestMathPoint == null) return null;

    return SnapResult(
      x: closestMathPoint.dx,
      y: closestMathPoint.dy,
      pixelDistance: math.sqrt(minSqDist),
      series: series,
    );
  }
}
