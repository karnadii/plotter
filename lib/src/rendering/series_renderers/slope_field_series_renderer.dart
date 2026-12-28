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

/// Returns the centered pixel endpoints for a slope-field segment.
///
/// The input vector [rawDeltaPx] is in pixel space; only the output length
/// is clamped to [lengthPx] pixels so non-square viewports preserve the
/// visible slope.
({Offset start, Offset end}) slopeFieldSegmentEndpoints({
  required Offset originPx,
  required Offset rawDeltaPx,
  required double lengthPx,
}) {
  final magnitude = rawDeltaPx.distance;
  if (!magnitude.isFinite ||
      magnitude <= 0.0 ||
      !lengthPx.isFinite ||
      lengthPx <= 0.0) {
    return (start: originPx, end: originPx);
  }

  final halfDelta = rawDeltaPx * (lengthPx / magnitude / 2.0);
  return (start: originPx - halfDelta, end: originPx + halfDelta);
}

/// Renders [SlopeFieldSeries] as a grid of short slope segments (with
/// optional arrowheads) plus any solution trajectories.
class SlopeFieldSeriesRenderer extends SeriesRenderer {
  // Cached paints — safe to mutate because renderers are singletons
  // and Flutter's render pipeline is single-threaded and synchronous.
  final _fieldPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _trajectoryPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;

  /// Paints the slope-field grid and the sampled trajectories onto [canvas],
  /// spacing segments adaptively so density stays roughly constant in pixels.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color assignedColor,
  ) {
    if (sampled is! SampledSlopeFieldSeries) {
      assert(false, 'SlopeFieldSeriesRenderer received invalid series');
      return;
    }

    final series = sampled.source as SlopeFieldSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;

    final fieldPaint = _fieldPaint
      ..color = PlotConstants.applyOpacity(
        assignedColor,
        series.fieldOpacity * opacity,
      )
      ..strokeWidth = series.fieldLineWidth ?? 1.0;

    final trajectoryPaint = _trajectoryPaint
      ..color = PlotConstants.applyOpacity(
        series.trajectoryColor ?? assignedColor,
        opacity,
      )
      ..strokeWidth =
          series.trajectoryWidth ??
          series.style?.lineWidth ??
          ctx.config.theme.lineWidth;

    final dashPattern = style?.dashPattern;

    // Draw field
    final density = series.resolution;
    if (density <= 0) return;
    final grid = FieldGrid.of(ctx, yAxis: series.yAxis, resolution: density);
    final cellPx = grid.cellPixels;
    final arrowLenPx = cellPx * 0.7;

    for (final s in sampled.field) {
      // Reject non-finite math inputs BEFORE mapping: mapX/mapY sanitize
      // them to a finite padding sentinel, so a pixel-space check would
      // never see the discontinuity.
      if (!s.x.isFinite || !s.y.isFinite || !s.dx.isFinite || !s.dy.isFinite) {
        continue;
      }
      final originPx = Offset(
        ctx.mapX(s.x),
        ctx.mapYForAxis(s.y, series.yAxis),
      );
      final segment = slopeFieldSegmentEndpoints(
        originPx: originPx,
        rawDeltaPx: grid.canvasDelta(s.x, s.y, s.dx, s.dy),
        lengthPx: arrowLenPx,
      );
      final p1 = segment.start;
      final p2 = segment.end;

      // Skip degenerate samples (NaN slopes from expressions like
      // 1/x) before drawing. The field paint uses StrokeCap.round,
      // so a zero-length drawLine would otherwise render a small
      // filled dot at the cell center.
      if (p1 == p2) {
        continue;
      }

      canvas.drawLine(p1, p2, fieldPaint);

      // Arrowheads are opt-out via SlopeFieldSeries.showArrowheads: a
      // direction field is undirected (slope only), so heads are
      // decoration, not information. Default true preserves the
      // existing look. Only draw one when the segment is long enough.
      if (series.showArrowheads) {
        final segmentLen = (p2 - p1).distance;
        if (segmentLen > 0.5) {
          final angle = math.atan2(p2.dy - p1.dy, p2.dx - p1.dx);
          final aLen = math.min(arrowLenPx * 0.25, segmentLen * 0.5);
          drawArrowhead(canvas, p2, angle, aLen, fieldPaint);
        }
      }
    }

    // Draw trajectories
    for (final traj in sampled.trajectories) {
      if (traj.points.isEmpty) continue;

      // Break at non-finite points: one NaN poisons the whole segment
      // into a streak (same policy as DataSeriesRenderer). Invalid
      // points (e.g. outside log representability) break too. The
      // finiteness check must happen in math space — mapX sanitizes NaN
      // to a finite sentinel before it can be inspected in pixels.
      final path = Path();
      var penDown = false;
      for (final p in traj.points) {
        if (!p.valid || !p.x.isFinite || !p.y.isFinite) {
          penDown = false;
          continue;
        }
        final px = ctx.mapX(p.x);
        final py = ctx.mapYForAxis(p.y, series.yAxis);
        if (!px.isFinite || !py.isFinite) {
          penDown = false;
          continue;
        }
        if (!penDown) {
          path.moveTo(px, py);
          penDown = true;
        } else {
          path.lineTo(px, py);
        }
      }

      strokeWithDash(canvas, path, trajectoryPaint, dashPattern);
    }
  }
}
