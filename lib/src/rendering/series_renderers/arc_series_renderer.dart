import 'package:material_ui/material_ui.dart';

import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../drawing/ellipse_arc.dart';
import '../drawing/geometry_helpers.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../drawing/shape_label.dart';

/// Renders [ArcSeries]: the exact arc, or the sector between it and the center.
class ArcSeriesRenderer extends SeriesRenderer {
  /// Creates an arc renderer.
  const ArcSeriesRenderer();

  static EllipseArc _shape(SampledArcSeries sampled) => EllipseArc(
    sampled.center,
    sampled.radius,
    sampled.radius,
    start: sampled.startAngle,
    sweep: sampled.endAngle - sampled.startAngle,
  );

  static bool _isDrawn(SampledArcSeries sampled) =>
      sampled.isDefined &&
      (sampled.endAngle - sampled.startAngle).abs() >= 1e-12;

  /// Draws the arc, and the sector inside it when it is filled.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledArcSeries || !_isDrawn(sampled)) return;
    final series = sampled.source as ArcSeries;
    final shape = _shape(sampled);
    paintShape(
      canvas,
      ctx,
      shape.path(ctx, series.yAxis, toCenter: series.filled),
      style: series.style,
      color: color,
      filled: series.filled,
    );
    paintShapeLabel(
      canvas,
      ctx,
      series,
      color,
      shape.points(ctx, series.yAxis),
      center: ctx.worldToCanvas(shape.center, series.yAxis),
    );
  }

  /// Whether [canvasPosition] is inside, when the shape is filled.
  @override
  bool covers(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) =>
      sampled is SampledArcSeries &&
      _isDrawn(sampled) &&
      (sampled.source as ArcSeries).filled &&
      _shape(sampled)
          .path(ctx, sampled.source.yAxis, toCenter: true)
          .contains(canvasPosition);

  /// Returns the nearest point on the arc; its two ends count, the straight
  /// sides of a sector don't.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledArcSeries || !_isDrawn(sampled)) return null;
    return nearestOnWorldCurve(
      canvasPosition,
      _shape(sampled).at,
      ctx: ctx,
      series: sampled.source,
    );
  }
}
