import 'package:material_ui/material_ui.dart';

import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../drawing/geometry_helpers.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../drawing/shape_label.dart';

/// Renders [PolygonSeries] as an outline with an optional fill.
///
/// Edges are straight in world units, so on a logarithmic axis they bend like
/// any other straight line. An open polyline is filled as if it were closed.
class PolygonSeriesRenderer extends SeriesRenderer {
  /// Creates a polygon renderer.
  const PolygonSeriesRenderer();

  static MappedRun _outline(
    SampledPolygonSeries sampled,
    PolygonSeries series,
    PlotRenderContext ctx,
  ) => mapWorldPolygon(
    sampled.vertices,
    ctx: ctx,
    yAxis: series.yAxis,
    closed: series.closed && sampled.vertices.length > 2,
  );

  static Offset _middle(List<Offset> points) =>
      points.reduce((a, b) => a + b) / points.length.toDouble();

  /// Draws the outline and the fill of [sampled] onto [canvas].
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledPolygonSeries || !sampled.isDefined) return;
    final series = sampled.source as PolygonSeries;
    final outline = _outline(sampled, series, ctx);
    paintShape(
      canvas,
      ctx,
      pathFromRuns([outline]),
      style: series.style,
      color: color,
      filled: series.filled && sampled.vertices.length > 2,
    );
    paintShapeLabel(
      canvas,
      ctx,
      series,
      color,
      outline.canvas,
      center: outline.closed ? _middle(outline.canvas) : null,
    );
  }

  /// Whether [canvasPosition] is inside, when the shape is filled.
  @override
  bool covers(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) =>
      sampled is SampledPolygonSeries &&
      sampled.isDefined &&
      (sampled.source as PolygonSeries).filled &&
      pathFromRuns([_outline(sampled, sampled.source as PolygonSeries, ctx)])
          .contains(canvasPosition);

  /// Returns the nearest point on the outline.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledPolygonSeries || !sampled.isDefined) return null;
    final series = sampled.source as PolygonSeries;
    final outline = _outline(sampled, series, ctx);
    return snapToWorldPolyline(
      canvasPosition: canvasPosition,
      worldPoints: outline.world,
      canvasPoints: outline.canvas,
      series: series,
    );
  }
}
