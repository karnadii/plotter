import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/guards.dart';
import '../resolved_config.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../../series/series_style.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';

/// Fills the band between two functions with a [RegionBetweenSeries].
///
/// The filled polygon is traced by walking the upper bound left-to-right and
/// the lower bound right-to-left, then closing the path. Rows that are
/// non-finite or unrepresentable on the current scales are skipped (the same
/// render-time guards the other series renderers use), so a log axis never
/// produces a streak along the plot edge. When the series' style supplies a
/// dash pattern, both boundary curves are also stroked with dashed outlines.
class RegionBetweenSeriesRenderer extends SeriesRenderer {
  // Cached paints — safe to mutate because renderers are singletons and
  // Flutter's render pipeline is single-threaded and synchronous.
  final _fillPaint = Paint()..style = PaintingStyle.fill;
  final _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// Draws the filled region onto [canvas] using the shared [ctx] projection.
  ///
  /// An empty (or fully unplottable) sample list draws nothing.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledRegionBetweenSeries) {
      assert(
        false,
        'RegionBetweenSeriesRenderer received invalid series: $sampled',
      );
      return;
    }
    final samples = sampled.samples;
    if (samples.isEmpty) return;

    final series = sampled.source as RegionBetweenSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final fillOpacity = style?.fillOpacity ?? 0.2;
    final dashPattern = style?.dashPattern;

    // Map both bounds for each row once, marking unplottable rows so the
    // polygon and the outlines share the exact same gap structure. mapX /
    // mapY sanitize NaN to the pad edge, so the guard must run on the math
    // values *before* projection (same contract as the other renderers).
    final upperPoints = <Offset>[];
    final lowerPoints = <Offset>[];
    for (final sample in samples) {
      if (!_plottable(ctx.config, sample)) continue;
      final cx = ctx.mapX(sample.x);
      final upperY = ctx.mapYForAxis(sample.upper, series.yAxis);
      final lowerY = ctx.mapYForAxis(sample.lower, series.yAxis);
      if (!cx.isFinite || !upperY.isFinite || !lowerY.isFinite) continue;
      upperPoints.add(Offset(cx, upperY));
      lowerPoints.add(Offset(cx, lowerY));
    }
    if (upperPoints.isEmpty) return;

    // Fill: upper left→right, lower right→left, then close.
    final fillPath = Path();
    fillPath.moveTo(upperPoints.first.dx, upperPoints.first.dy);
    for (var i = 1; i < upperPoints.length; i++) {
      fillPath.lineTo(upperPoints[i].dx, upperPoints[i].dy);
    }
    for (var i = lowerPoints.length - 1; i >= 0; i--) {
      fillPath.lineTo(lowerPoints[i].dx, lowerPoints[i].dy);
    }
    fillPath.close();

    _fillPaint.color = PlotConstants.applyOpacity(
      style?.fillColor ?? color,
      fillOpacity * opacity,
    );
    canvas.drawPath(fillPath, _fillPaint);

    // Optional dashed outlines of both boundary curves. Skipped entirely
    // when no dash pattern is supplied (the fill alone is the default look).
    if (dashPattern == null || dashPattern.isEmpty) return;
    _linePaint
      ..color = PlotConstants.applyOpacity(color, opacity)
      ..strokeWidth = _lineWidth(style, ctx.config);

    final upperPath = _polyline(upperPoints);
    final lowerPath = _polyline(lowerPoints);
    strokeWithDash(
      canvas,
      upperPath,
      _linePaint,
      dashPattern,
      visible: ctx.dataRect,
    );
    strokeWithDash(
      canvas,
      lowerPath,
      _linePaint,
      dashPattern,
      visible: ctx.dataRect,
    );
  }

  /// Returns the sample on the upper polyline nearest [canvasPosition], or
  /// `null` when the series is empty / no row is plottable on the scales.
  /// Mirrors the render path's finite + log guards so NaN can never win the
  /// nearest-point race.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledRegionBetweenSeries) return null;
    final samples = sampled.samples;
    if (samples.isEmpty) return null;
    final series = sampled.source as RegionBetweenSeries;

    RegionBetweenSample? closest;
    var minSqDist = double.infinity;
    for (final sample in samples) {
      if (!_plottable(ctx.config, sample)) continue;
      final cx = ctx.mapX(sample.x);
      final cy = ctx.mapYForAxis(sample.upper, series.yAxis);
      final dx = cx - canvasPosition.dx;
      final dy = cy - canvasPosition.dy;
      final sqDist = dx * dx + dy * dy;
      if (sqDist < minSqDist) {
        minSqDist = sqDist;
        closest = sample;
      }
    }
    if (closest == null) return null;

    return SnapResult(
      x: closest.x,
      y: closest.upper,
      pixelDistance: math.sqrt(minSqDist),
      series: series,
    );
  }

  /// Render-time guard shared by paint and snap: finite math coordinates
  /// that are representable on the active (possibly logarithmic) scales.
  static bool _plottable(ResolvedConfig config, RegionBetweenSample sample) =>
      sample.x.isFinite &&
      sample.upper.isFinite &&
      sample.lower.isFinite &&
      isPlottableOnScales(
        xScale: config.scale.xScale,
        yScale: config.scale.yScale,
        x: sample.x,
        y: sample.upper,
      ) &&
      isPlottableOnScales(
        xScale: config.scale.xScale,
        yScale: config.scale.yScale,
        x: sample.x,
        y: sample.lower,
      );

  static double _lineWidth(SeriesStyle? style, ResolvedConfig config) {
    final width = style?.lineWidth ?? config.theme.lineWidth;
    return width.isFinite && width > 0 ? width : 1.0;
  }

  static Path _polyline(List<Offset> points) {
    final path = Path();
    path.moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    return path;
  }
}
