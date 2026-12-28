import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../drawing/field_grid.dart';
import '../drawing/series_render_helpers.dart';

/// Scales a raw pixel-space vector field delta to the desired display length.
Offset scaleVectorFieldPixelDelta({
  required Offset rawDelta,
  required double maxAllowedPx,
  required double maxPixelMagnitude,
  required bool normalize,
}) {
  final magnitude = rawDelta.distance;
  if (!magnitude.isFinite || magnitude <= 0.0) return Offset.zero;

  final denominator = normalize ? magnitude : maxPixelMagnitude;
  if (!denominator.isFinite || denominator <= 0.0) return Offset.zero;

  return rawDelta * (maxAllowedPx / denominator);
}

/// Renders [VectorFieldSeries] as a grid of arrows scaled to a fixed pixel
/// length, with optional magnitude coloring and optional normalization.
class VectorFieldSeriesRenderer extends SeriesRenderer {
  // Cached paint — safe to mutate because renderers are singletons
  // and Flutter's render pipeline is single-threaded and synchronous.
  final _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Resolves the per-arrow color for [magnitude] through the magnitude
  /// ramp. Static (no per-cell closure allocation) — [fallback] is the
  /// series base color used when no ramp is configured.
  static Color colorForMagnitude({
    required double magnitude,
    required List<Color>? magColors,
    required double magMin,
    required double magMax,
    required Color fallback,
    required double opacity,
  }) {
    if (magColors == null) return fallback;
    // A non-finite magnitude (e.g. Inf from an overflowed expression)
    // would make the ramp index NaN and floor() would throw.
    if (!magnitude.isFinite) return fallback;
    final span = magMax - magMin;
    if (!span.isFinite || span <= 0) {
      return PlotConstants.applyOpacity(magColors.first, opacity);
    }
    final t = (magnitude - magMin) / span;
    final clamped = t.isFinite ? t.clamp(0.0, 1.0).toDouble() : 0.0;
    Color base;
    if (magColors.length == 1) {
      base = magColors.first;
    } else {
      final scaled = clamped * (magColors.length - 1);
      final idx = scaled.floor().clamp(0, magColors.length - 2);
      final fraction = scaled - idx;
      base =
          Color.lerp(magColors[idx], magColors[idx + 1], fraction) ?? fallback;
    }
    // Apply series opacity on top of the ramp output so the
    // full color domain honors style.opacity.
    return PlotConstants.applyOpacity(base, opacity);
  }

  /// Paints one arrow per sampled cell onto [canvas], scaling arrow length
  /// to the configured maximum pixel size and applying the magnitude ramp.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color assignedColor,
  ) {
    if (sampled is! SampledVectorFieldSeries) {
      assert(false, 'VectorFieldSeriesRenderer received invalid series');
      return;
    }

    final series = sampled.source as VectorFieldSeries;
    if (sampled.samples.isEmpty) return;

    final style = series.style;
    final opacity = style?.opacity ?? 1.0;

    final paint = _paint
      ..color = PlotConstants.applyOpacity(assignedColor, opacity)
      ..strokeWidth = series.style?.lineWidth ?? 1.0;

    final dashPattern = style?.dashPattern;

    final density = series.resolution;
    if (density <= 0) return;
    final grid = FieldGrid.of(ctx, yAxis: series.yAxis, resolution: density);
    final cellPx = grid.cellPixels;
    final maxAllowedPx = cellPx * 0.8;
    if (maxAllowedPx <= 0) return;

    // Accumulate each arrow's origin, pixel delta and math magnitude in
    // ONE mapping pass; the second loop below only does cheap arithmetic,
    // avoiding a second mapX/mapYForAxis per cell (~6400 arrows).
    final arrows = <({Offset origin, Offset rawDelta, double magnitude})>[];
    double maxPixelMagnitude = 0.0;
    for (final s in sampled.samples) {
      final origin = Offset(ctx.mapX(s.x), ctx.mapYForAxis(s.y, series.yAxis));
      final delta = grid.canvasDelta(s.x, s.y, s.dx, s.dy);
      final rawDelta = delta.isFinite ? delta : Offset.zero;
      arrows.add((origin: origin, rawDelta: rawDelta, magnitude: s.magnitude));
      final pixelMagnitude = rawDelta.distance;
      if (pixelMagnitude > maxPixelMagnitude) {
        maxPixelMagnitude = pixelMagnitude;
      }
    }

    if (maxPixelMagnitude == 0) return;

    // Magnitude coloring: resolve the active range once per
    // render. Static (user-supplied) bounds win; otherwise the
    // sampled range drives the ramp so the legend follows the
    // viewport automatically.
    final magColors = series.magnitudeColors;
    double magMin = series.minMagnitude ?? sampled.computedMinMagnitude ?? 0.0;
    double magMax = series.maxMagnitude ?? sampled.computedMaxMagnitude ?? 1.0;
    // An absolute 1e-9 epsilon falls below one ULP once |magMin| passes
    // ~1e7, leaving a zero span and a 0/0 ramp index. Scale it relative.
    final eps = math.max(1e-9, magMin.abs() * 1e-9);
    if (!magMin.isFinite || !magMax.isFinite || magMax <= magMin + eps) {
      magMax = magMin + eps;
    }
    final baseArrowColor = paint.color;
    final scratchPath = Path();
    final arrowLen = math.min(5.0, maxAllowedPx * 0.3);

    for (final arrow in arrows) {
      final deltaPx = scaleVectorFieldPixelDelta(
        rawDelta: arrow.rawDelta,
        maxAllowedPx: maxAllowedPx,
        maxPixelMagnitude: maxPixelMagnitude,
        normalize: series.normalize,
      );
      if (deltaPx == Offset.zero) continue;

      final endPx = arrow.origin + deltaPx;

      // Per-arrow color (only varies when magnitude coloring is on).
      paint.color = colorForMagnitude(
        magnitude: arrow.magnitude,
        magColors: magColors,
        magMin: magMin,
        magMax: magMax,
        fallback: baseArrowColor,
        opacity: opacity,
      );

      // Arrowheads are gated on pixel length, not math magnitude: with
      // normalize=true every arrow has the same visible length even near
      // a singularity. The 0.5 px threshold keeps heads off arrows that
      // would otherwise collapse to a single dot.
      final drawHead = deltaPx.distance > 0.5;
      if (dashPattern != null && dashPattern.isNotEmpty) {
        scratchPath
          ..reset()
          ..moveTo(arrow.origin.dx, arrow.origin.dy)
          ..lineTo(endPx.dx, endPx.dy);
        if (drawHead) {
          final angle = math.atan2(deltaPx.dy, deltaPx.dx);
          final angle1 = angle + math.pi * 0.85;
          final angle2 = angle - math.pi * 0.85;
          scratchPath
            ..moveTo(endPx.dx, endPx.dy)
            ..lineTo(
              endPx.dx + math.cos(angle1) * arrowLen,
              endPx.dy + math.sin(angle1) * arrowLen,
            )
            ..moveTo(endPx.dx, endPx.dy)
            ..lineTo(
              endPx.dx + math.cos(angle2) * arrowLen,
              endPx.dy + math.sin(angle2) * arrowLen,
            );
        }
        strokeWithDash(canvas, scratchPath, paint, dashPattern);
      } else {
        canvas.drawLine(arrow.origin, endPx, paint);
        if (drawHead) {
          final angle = math.atan2(deltaPx.dy, deltaPx.dx);
          drawArrowhead(canvas, endPx, angle, arrowLen, paint);
        }
      }
    }
  }
}
