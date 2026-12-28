import 'package:material_ui/material_ui.dart';

import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../drawing/geometry_helpers.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../drawing/shape_label.dart';

/// Renders [RectangleSeries] as an outline with an optional fill.
class RectangleSeriesRenderer extends SeriesRenderer {
  /// Creates a rectangle renderer.
  const RectangleSeriesRenderer();

  static MappedRun _outline(
    SampledRectangleSeries sampled,
    RectangleSeries series,
    PlotRenderContext ctx,
  ) => mapWorldPolygon(
    sampled.corners,
    ctx: ctx,
    yAxis: series.yAxis,
    closed: true,
  );

  /// Draws the outline and the fill of [sampled] onto [canvas].
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledRectangleSeries || !sampled.isDefined) return;
    final series = sampled.source as RectangleSeries;
    final outline = _outline(sampled, series, ctx);
    paintShape(
      canvas,
      ctx,
      pathFromRuns([outline]),
      style: series.style,
      color: color,
      filled: series.filled,
    );
    paintShapeLabel(
      canvas,
      ctx,
      series,
      color,
      outline.canvas,
      center: ctx.worldToCanvas(sampled.center, series.yAxis),
    );
  }

  /// Whether [canvasPosition] is inside, when the shape is filled.
  @override
  bool covers(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) =>
      sampled is SampledRectangleSeries &&
      sampled.isDefined &&
      (sampled.source as RectangleSeries).filled &&
      pathFromRuns([_outline(sampled, sampled.source as RectangleSeries, ctx)])
          .contains(canvasPosition);

  /// Returns the nearest point on the outline.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledRectangleSeries || !sampled.isDefined) return null;
    final series = sampled.source as RectangleSeries;
    final outline = _outline(sampled, series, ctx);
    return snapToWorldPolyline(
      canvasPosition: canvasPosition,
      worldPoints: outline.world,
      canvasPoints: outline.canvas,
      series: series,
    );
  }
}
