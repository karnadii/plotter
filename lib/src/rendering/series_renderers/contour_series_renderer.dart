import 'package:material_ui/material_ui.dart';

import '../drawing/halo_text.dart';
import '../../series/plot_series.dart';
import '../../frame/plot_frame.dart';
import '../drawing/color_ramp.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../../core/constants.dart';
import '../../core/plot_number_formatter.dart';
import '../drawing/contour_grid.dart';
import '../../core/label_layout_cache.dart';

/// Renders [ContourSeries] as banded fills, isoline strokes, and labels.
class ContourSeriesRenderer extends SeriesRenderer {
  // Cached paints — safe to mutate because renderers are singletons
  // and Flutter's render pipeline is single-threaded and synchronous.
  final _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  final _fillPaint = Paint()..style = PaintingStyle.fill;

  @override
  bool isBackdrop(SampledSeries sampled) {
    final source = sampled.source;
    return source is ContourSeries && source.filled;
  }

  /// Paints the contour bands (when filled), strokes for each level, and
  /// numeric labels (when labeled) from [sampled] onto [canvas].
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color assignedColor,
  ) {
    if (sampled is! SampledContourSeries) {
      assert(false, 'ContourSeriesRenderer received invalid series: $sampled');
      return;
    }

    final series = sampled.source as ContourSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final lineWidth = style?.lineWidth ?? ctx.config.theme.lineWidth;

    if (opacity <= 0.0) return;

    final paint = _paint
      ..color = PlotConstants.applyOpacity(assignedColor, opacity)
      ..strokeWidth = lineWidth;

    final grid = _gridOf(ctx, sampled, series);
    final levelColors = series.levelColors;

    // One path per band, drawn first so the lines sit on top.
    if (series.filled) {
      // Bands go by ascending level; the lines below keep the given order,
      // which their colors are matched to.
      final sorted = sampled.levels.toSet().toList()..sort();
      final bounds = [double.negativeInfinity, ...sorted, double.infinity];
      final areas = grid.regionPaths(bounds);
      for (var band = 0; band < bounds.length - 1; band++) {
        final color = levelColors == null
            ? colorOnRamp(
                z: band.toDouble(),
                minZ: 0,
                maxZ: bounds.length - 2,
                colors: PlotConstants.defaultHeatmapColors,
              )
            : levelColors[band % levelColors.length];
        _fillPaint.color = PlotConstants.applyOpacity(
          color,
          series.fillOpacity * opacity,
        );
        canvas.drawPath(areas[band], _fillPaint);
      }
    }

    final baseColor = paint.color;
    final labels = <({Offset at, TextPainter painter})>[];
    for (final (i, level) in sampled.levels.indexed) {
      final color = levelColors != null && i < levelColors.length
          ? PlotConstants.applyOpacity(levelColors[i], opacity)
          : baseColor;
      final lines = grid.linesAt(level, skipJumps: true);
      strokeContourLines(
        canvas,
        lines,
        paint..color = color,
        style?.dashPattern,
      );
      if (!series.labeled) continue;
      final anchor = contourLabelAnchor(lines, ctx.dataRect);
      if (anchor == null) continue;
      final painter = LabelLayoutCache.instance.acquire(
        ctx.config.localizations.localizeNumber(
          PlotNumberFormatter.format(level),
        ),
        ctx.config.textStyle(
          style: series.labelStyle,
          color: color,
          fontSize: PlotConstants.labelFontSize * 0.9,
        ),
      );
      labels.add((
        at: anchor - Offset(painter.width / 2, painter.height / 2),
        painter: painter,
      ));
    }
    // Labels come last, so no line of another level runs through them.
    for (final (:at, :painter) in labels) {
      paintTextWithHalo(canvas, painter, at, ctx.config.theme.backgroundColor);
    }
  }

  static ContourGrid _gridOf(
    PlotRenderContext ctx,
    SampledContourSeries sampled,
    ContourSeries series,
  ) => ContourGrid.of(ctx, sampled.grid, series.yAxis);

  /// Finds the nearest isoline point across all target levels and returns it
  /// in math coordinates along with pixel distance to [canvasPosition].
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledContourSeries) {
      assert(false, 'ContourSeriesRenderer received invalid series');
      return null;
    }

    final series = sampled.source as ContourSeries;

    final grid = _gridOf(ctx, sampled, series);
    final nearest = nearestOnContour([
      for (final level in sampled.levels)
        ...grid.linesAt(level, skipJumps: true),
    ], canvasPosition);
    if (nearest == null) return null;
    return SnapResult(
      x: ctx.unmapX(nearest.point.dx),
      y: ctx.unmapYForAxis(nearest.point.dy, series.yAxis),
      pixelDistance: nearest.distance,
      series: series,
    );
  }
}
