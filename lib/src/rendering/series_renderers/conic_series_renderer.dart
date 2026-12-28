import 'dart:ui';

import '../../core/math/conic_kernel.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../drawing/geometry_helpers.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../drawing/shape_label.dart';

/// Renders [ConicSeries] from its exact shape: every branch is cut at the edges
/// of the view and drawn as a smooth curve in between.
class ConicSeriesRenderer extends SeriesRenderer {
  /// Creates a conic renderer.
  const ConicSeriesRenderer();

  /// The parts of the conic in and just around the view.
  static List<Offset Function(double t)> _curves(
    SampledConicSeries sampled,
    PlotRenderContext ctx,
  ) {
    final yAxis = sampled.source.yAxis;
    // A little more than the view, so that no line ends inside it.
    final canvas = ctx.dataRect.inflate(20);
    final view = Rect.fromPoints(
      ctx.canvasToWorld(canvas.topLeft, yAxis),
      ctx.canvasToWorld(canvas.bottomRight, yAxis),
    );
    return [
      for (final branch in conicBranches(sampled.conic))
        for (final (from, to) in branch.within(sampled.conic, view))
          (t) => branch.at(from + (to - from) * t),
    ];
  }

  /// Draws the conic onto [canvas].
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledConicSeries || !sampled.isDefined) return;
    final series = sampled.source as ConicSeries;
    final runs = [
      for (final curve in _curves(sampled, ctx))
        mapWorldCurve(
          curve,
          ctx: ctx,
          yAxis: series.yAxis,
          pieces: 24,
          curved: true,
        ),
    ];
    if (runs.isEmpty) return;
    paintShape(
      canvas,
      ctx,
      pathFromRuns(runs),
      style: series.style,
      color: color,
      filled: false,
    );
    paintShapeLabel(canvas, ctx, series, color, runs.first.canvas, along: 0.75);
  }

  /// Returns the nearest point on the conic.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledConicSeries || !sampled.isDefined) return null;
    return closestOf([
      for (final curve in _curves(sampled, ctx))
        nearestOnWorldCurve(
          canvasPosition,
          curve,
          ctx: ctx,
          series: sampled.source,
        ),
    ]);
  }
}
