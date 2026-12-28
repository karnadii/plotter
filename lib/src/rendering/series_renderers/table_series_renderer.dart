import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/enums.dart';
import '../../core/guards.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../drawing/point_shape_painter.dart';

/// Renders resolved [TableSeries] columns against the row index.
class TableSeriesRenderer extends SeriesRenderer {
  final _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _pointPaint = Paint()..style = PaintingStyle.fill;

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledTableSeries) {
      assert(false, 'TableSeriesRenderer received invalid series: $sampled');
      return;
    }
    final series = sampled.source as TableSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final radius = defaultPointMarkerRadius(
      pointRadius: style?.pointRadius,
      styleLineWidth: style?.lineWidth,
      fallbackLineWidth: ctx.config.theme.lineWidth,
    );
    final dashPattern = style?.dashPattern;
    final shape = style?.pointShape;
    final arrows = style?.arrows ?? ArrowDirection.none;
    final listColors = style?.listColors;

    for (
      var columnIndex = 0;
      columnIndex < sampled.columns.length;
      columnIndex++
    ) {
      final column = sampled.columns[columnIndex];
      final columnColor = _resolveColumnColor(
        column,
        listColors,
        columnIndex,
        color,
      );
      final lineColor = PlotConstants.applyOpacity(columnColor, opacity);
      final showLines = column.showLines ?? series.showLines;
      final showPoints = column.showPoints ?? series.showPoints;
      _linePaint
        ..color = lineColor
        ..strokeWidth = style?.lineWidth ?? ctx.config.theme.lineWidth;
      _pointPaint.color = lineColor;

      if (showLines && column.values.length >= 2) {
        final path = Path();
        var started = false;
        for (var row = 0; row < column.values.length; row++) {
          final value = column.values[row];
          if (!value.isFinite ||
              !isPlottableOnScales(
                xScale: ctx.config.scale.xScale,
                yScale: ctx.config.scale.yScale,
                x: row.toDouble(),
                y: value,
              )) {
            started = false;
            continue;
          }
          final x = ctx.mapX(row.toDouble());
          final y = ctx.mapYForAxis(value, series.yAxis);
          if (!started) {
            path.moveTo(x, y);
            started = true;
          } else {
            path.lineTo(x, y);
          }
        }
        strokeWithDash(
          canvas,
          path,
          _linePaint,
          dashPattern,
          visible: ctx.dataRect,
        );
        // Columns are open polylines; heads derive from the open path and
        // drawArrowheads supplies its own filled paint.
        if (arrows != ArrowDirection.none) {
          drawArrowheads(canvas, path, lineColor, arrows);
        }
      }

      if (showPoints && radius.isFinite && radius > 0) {
        for (var row = 0; row < column.values.length; row++) {
          final value = column.values[row];
          if (!value.isFinite ||
              !isPlottableOnScales(
                xScale: ctx.config.scale.xScale,
                yScale: ctx.config.scale.yScale,
                x: row.toDouble(),
                y: value,
              )) {
            continue;
          }
          final center = Offset(
            ctx.mapX(row.toDouble()),
            ctx.mapYForAxis(value, series.yAxis),
          );
          if (shape == null) {
            canvas.drawCircle(center, radius, _pointPaint);
          } else {
            drawPointShape(canvas, center, radius, _pointPaint, shape: shape);
          }
        }
      }
    }
  }

  /// Resolves a column's base color. An explicit per-column [SampledTableColumn.color]
  /// wins over the series palette. `color` already carries the painter's
  /// selection dimming (`plot_painter.dart`), so fold its alpha into both
  /// sources — otherwise overridden columns stay bright while a non-selected
  /// single-color series dims.
  Color _resolveColumnColor(
    SampledTableColumn column,
    List<Color>? listColors,
    int columnIndex,
    Color color,
  ) {
    final base = column.color ?? _columnColor(listColors, columnIndex, color);
    if (column.color == null) return base;
    return base.withValues(alpha: base.a * color.a);
  }

  /// Fallback color from the series palette / `listColors` style.
  Color _columnColor(List<Color>? listColors, int columnIndex, Color color) {
    if (listColors == null || listColors.isEmpty) return color;
    final listed = listColors[columnIndex % listColors.length];
    return listed.withValues(alpha: listed.a * color.a);
  }

  /// Returns the nearest resolved table value to [canvasPosition], mirroring
  /// the point-series snap behavior across every column.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledTableSeries) return null;
    if (sampled.columns.isEmpty) return null;

    final series = sampled.source as TableSeries;

    double? bestX;
    double? bestY;
    var minSqDist = double.infinity;
    for (final column in sampled.columns) {
      for (var row = 0; row < column.values.length; row++) {
        final value = column.values[row];
        final x = row.toDouble();
        if (!value.isFinite ||
            !isPlottableOnScales(
              xScale: ctx.config.scale.xScale,
              yScale: ctx.config.scale.yScale,
              x: x,
              y: value,
            )) {
          continue;
        }
        final cx = ctx.mapX(x);
        final cy = ctx.mapYForAxis(value, series.yAxis);
        final dx = cx - canvasPosition.dx;
        final dy = cy - canvasPosition.dy;
        final sqDist = dx * dx + dy * dy;
        if (sqDist < minSqDist) {
          minSqDist = sqDist;
          bestX = x;
          bestY = value;
        }
      }
    }

    if (bestX == null || bestY == null) return null;
    return SnapResult(
      x: bestX,
      y: bestY,
      pixelDistance: math.sqrt(minSqDist),
      series: series,
    );
  }
}
