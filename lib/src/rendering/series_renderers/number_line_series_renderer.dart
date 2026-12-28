import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../frame/plot_frame.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../../core/constants.dart';

/// Visible, clipped number-line interval in canvas coordinates.
///
/// Returns `null` only for genuinely degenerate mappings (non-finite or
/// inverted bounds, or an interval entirely outside the data rect). A
/// finite-but-huge bound that overflows [mapX] to infinity is resolved to
/// the matching data edge: such a line still covers the viewport.
({double startX, double endX})? numberLineVisibleInterval({
  required double? min,
  required double? max,
  required double dataLeft,
  required double dataRight,
  required double Function(double value) mapX,
}) {
  if (min != null && !min.isFinite) return null;
  if (max != null && !max.isFinite) return null;
  if (min == null && max == null) return null;
  if (min != null && max != null && min > max) return null;

  // A finite value like 1e308 can overflow `mapX` to +/-Infinity. Clamp by
  // the direction of the overflow: -Infinity reaches the left data edge,
  // +Infinity the right one. A ray spanning the viewport therefore stays
  // visible instead of being dropped, while an interval wholly off-screen
  // still fails the degenerate checks below. NaN has no direction and is
  // left non-finite so the guard rejects it.
  double resolve(double? value, double nullFallback) {
    if (value == null) return nullFallback;
    final mapped = mapX(value);
    return mapped.isInfinite
        ? (mapped.isNegative ? dataLeft : dataRight)
        : mapped;
  }

  final mappedStart = resolve(min, dataLeft);
  final mappedEnd = resolve(max, dataRight);
  if (!mappedStart.isFinite || !mappedEnd.isFinite) return null;
  if (mappedEnd < dataLeft || mappedStart > dataRight) return null;

  final startX = mappedStart.clamp(dataLeft, dataRight).toDouble();
  final endX = mappedEnd.clamp(dataLeft, dataRight).toDouble();
  if (startX > endX) return null;

  return (startX: startX, endX: endX);
}

/// Renders [NumberLineSeries] as a horizontal line segment with inclusive/
/// exclusive endpoint markers at the configured y-level.
class NumberLineSeriesRenderer extends SeriesRenderer {
  // Cached paints — safe to mutate because renderers are singletons
  // and Flutter's render pipeline is single-threaded and synchronous.
  final _paint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = true;
  final _fillPaint = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;
  final _bgPaint = Paint()..style = PaintingStyle.fill;

  /// Paints the number-line interval onto [canvas], drawing filled or hollow
  /// endpoint circles based on inclusivity.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color assignedColor,
  ) {
    if (sampled is! SampledNumberLineSeries) {
      assert(
        false,
        'NumberLineSeriesRenderer received invalid series: $sampled',
      );
      return;
    }

    final series = sampled.source as NumberLineSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final lineWidth = style?.lineWidth ?? ctx.config.theme.lineWidth;
    final dashPattern = style?.dashPattern;

    // NaN <= 0 is false, and applyOpacity would clamp it to fully opaque —
    // skip the series instead of drawing an opaque line.
    if (!opacity.isFinite || opacity <= 0.0) return;

    final paint = _paint
      ..color = PlotConstants.applyOpacity(assignedColor, opacity)
      ..strokeWidth = lineWidth;

    final fillPaint = _fillPaint
      ..color = PlotConstants.applyOpacity(assignedColor, opacity);

    final min = sampled.min;
    final max = sampled.max;
    final yLevel = sampled.yLevel;

    final visibleInterval = numberLineVisibleInterval(
      min: min,
      max: max,
      dataLeft: ctx.dataRect.left,
      dataRight: ctx.dataRect.right,
      mapX: ctx.mapX,
    );
    if (visibleInterval == null) return;
    if (!yLevel.isFinite) return;

    final yPix = ctx.mapYForAxis(yLevel, series.yAxis);

    // Negative lineWidth (or a degenerate mapping) must not reach
    // drawCircle, which asserts on negative radius. No canvas.save()
    // has happened yet, so this is a bare return.
    final radius = lineWidth * 2.0;
    if (!radius.isFinite || radius <= 0 || !yPix.isFinite) return;

    // Draw the main line
    final double startX = visibleInterval.startX;
    final double endX = visibleInterval.endX;

    canvas.save();
    canvas.clipRect(ctx.dataRect);

    // Honour the inherited dashPattern on the stroke geometry. A non-dashed
    // line keeps the allocation-free drawLine path.
    if (dashPattern != null && dashPattern.isNotEmpty) {
      final linePath = Path()
        ..moveTo(startX, yPix)
        ..lineTo(endX, yPix);
      strokeWithDash(canvas, linePath, paint, dashPattern);
    } else {
      canvas.drawLine(Offset(startX, yPix), Offset(endX, yPix), paint);
    }

    // Draw the bounds (circles)
    final minEndpointX = min != null ? ctx.mapX(min) : null;
    final maxEndpointX = max != null ? ctx.mapX(max) : null;

    if (minEndpointX != null &&
        ctx.dataRect.left <= minEndpointX &&
        minEndpointX <= ctx.dataRect.right) {
      if (sampled.minInclusive) {
        canvas.drawCircle(Offset(minEndpointX, yPix), radius, fillPaint);
      } else {
        final bgPaint = _bgPaint
          ..color = PlotConstants.applyOpacity(
            ctx.config.theme.backgroundColor,
            opacity,
          );
        canvas.drawCircle(Offset(minEndpointX, yPix), radius, bgPaint);
        canvas.drawCircle(Offset(minEndpointX, yPix), radius, paint);
      }
    }

    if (maxEndpointX != null &&
        ctx.dataRect.left <= maxEndpointX &&
        maxEndpointX <= ctx.dataRect.right) {
      if (sampled.maxInclusive) {
        canvas.drawCircle(Offset(maxEndpointX, yPix), radius, fillPaint);
      } else {
        final bgPaint = _bgPaint
          ..color = PlotConstants.applyOpacity(
            ctx.config.theme.backgroundColor,
            opacity,
          );
        canvas.drawCircle(Offset(maxEndpointX, yPix), radius, bgPaint);
        canvas.drawCircle(Offset(maxEndpointX, yPix), radius, paint);
      }
    }
    canvas.restore();
  }
}
