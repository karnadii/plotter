import 'package:material_ui/material_ui.dart';

import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../drawing/ellipse_arc.dart';
import '../drawing/geometry_helpers.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../drawing/shape_label.dart';

/// Renders [EllipseSeries] as the exact ellipse, which a logarithmic axis bends.
class EllipseSeriesRenderer extends SeriesRenderer {
  /// Creates an ellipse renderer.
  const EllipseSeriesRenderer();

  static EllipseArc _shape(SampledEllipseSeries sampled) => EllipseArc(
    sampled.center,
    sampled.radiusX,
    sampled.radiusY,
    rotation: sampled.rotation,
  );

  /// Draws the outline of [sampled], and its area when it is filled.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledEllipseSeries || !sampled.isDefined) return;
    final series = sampled.source as EllipseSeries;
    final shape = _shape(sampled);
    paintShape(
      canvas,
      ctx,
      shape.path(ctx, series.yAxis),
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
      sampled is SampledEllipseSeries &&
      sampled.isDefined &&
      (sampled.source as EllipseSeries).filled &&
      _shape(sampled).path(ctx, sampled.source.yAxis).contains(canvasPosition);

  /// Returns the nearest point on the ellipse.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledEllipseSeries || !sampled.isDefined) return null;
    return nearestOnWorldCurve(
      canvasPosition,
      _shape(sampled).at,
      ctx: ctx,
      series: sampled.source,
    );
  }
}
