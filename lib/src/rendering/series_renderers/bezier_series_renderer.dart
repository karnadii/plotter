import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/math/bezier_kernel.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../drawing/geometry_helpers.dart';
import '../drawing/shape_label.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';

/// Renders [BezierSeries] as smooth curves, with an optional fill.
class BezierSeriesRenderer extends SeriesRenderer {
  /// Creates a Bézier renderer.
  const BezierSeriesRenderer();

  /// The pieces of the chain, as curves with `t` from 0 to 1.
  static Iterable<Offset Function(double t)> _pieces(
    SampledBezierSeries sampled,
  ) sync* {
    final SampledBezierSeries(:points, :degree) = sampled;
    for (var i = 0; i < points.length - 1; i += degree) {
      yield (t) => bezierPoint(points, i, degree, t);
    }
  }

  /// Linear axes only stretch the control points, so the canvas can draw the
  /// curve itself up to the third degree. All others become short lines.
  static Path _path(SampledBezierSeries sampled, PlotRenderContext ctx) {
    final SampledBezierSeries(:points, :degree) = sampled;
    final yAxis = sampled.source.yAxis;
    final path = Path();
    if (degree > 3 || hasLogAxis(ctx)) {
      for (final (i, piece) in _pieces(sampled).indexed) {
        final run = mapWorldCurve(
          piece,
          ctx: ctx,
          yAxis: yAxis,
          pieces: 4 * degree,
          curved: true,
        );
        if (i == 0) path.moveTo(run.canvas.first.dx, run.canvas.first.dy);
        for (final p in run.canvas.skip(1)) {
          path.lineTo(p.dx, p.dy);
        }
      }
      return path;
    }
    final at = [for (final p in points) ctx.worldToCanvas(p, yAxis)];
    path.moveTo(at.first.dx, at.first.dy);
    for (var i = 1; i < at.length; i += degree) {
      final end = at[i + degree - 1];
      switch (degree) {
        case 1:
          path.lineTo(end.dx, end.dy);
        case 2:
          path.quadraticBezierTo(at[i].dx, at[i].dy, end.dx, end.dy);
        default:
          path.cubicTo(
            at[i].dx,
            at[i].dy,
            at[i + 1].dx,
            at[i + 1].dy,
            end.dx,
            end.dy,
          );
      }
    }
    return path;
  }

  /// Draws the curve and the fill of [sampled] onto [canvas].
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledBezierSeries || !sampled.isDefined) return;
    final series = sampled.source as BezierSeries;
    paintShape(
      canvas,
      ctx,
      _path(sampled, ctx),
      style: series.style,
      color: color,
      filled: series.filled,
    );
    if (!series.showLabel) return;
    final outline = [
      for (final piece in _pieces(sampled))
        for (var i = 0; i <= 16; i++)
          ctx.worldToCanvas(piece(i / 16), series.yAxis),
    ];
    paintShapeLabel(
      canvas,
      ctx,
      series,
      color,
      outline,
      center: sampled.points.first == sampled.points.last
          ? outline.reduce((a, b) => a + b) / outline.length.toDouble()
          : null,
    );
  }

  /// Whether [canvasPosition] is inside, when the shape is filled.
  @override
  bool covers(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) =>
      sampled is SampledBezierSeries &&
      sampled.isDefined &&
      (sampled.source as BezierSeries).filled &&
      _path(sampled, ctx).contains(canvasPosition);

  /// Returns the nearest point on the curve.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledBezierSeries || !sampled.isDefined) return null;
    final SampledBezierSeries(:points, :degree, :source) = sampled;
    final at = [for (final p in points) ctx.worldToCanvas(p, source.yAxis)];
    SnapResult? best;
    for (final (i, piece) in _pieces(sampled).indexed) {
      // A piece stays inside the box around its control points.
      final box = at.sublist(i * degree, (i + 1) * degree + 1);
      if (best != null &&
          _distanceToBox(canvasPosition, box) >= best.pixelDistance) {
        continue;
      }
      final hit = nearestOnWorldCurve(
        canvasPosition,
        piece,
        ctx: ctx,
        series: source,
        pieces: 32,
      );
      best = closestOf([best, hit]);
    }
    return best;
  }

  static double _distanceToBox(Offset point, List<Offset> corners) {
    double outside(double at, Iterable<double> range) =>
        math.max(range.reduce(math.min) - at, at - range.reduce(math.max));
    return Offset(
      math.max(0, outside(point.dx, corners.map((p) => p.dx))),
      math.max(0, outside(point.dy, corners.map((p) => p.dy))),
    ).distance;
  }
}
