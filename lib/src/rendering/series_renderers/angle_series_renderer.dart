import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/plot_geometry.dart';
import '../../core/enums.dart';
import '../../core/plot_number_formatter.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../drawing/ellipse_arc.dart';
import '../drawing/geometry_helpers.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../../l10n/plot_localizations.dart';
import '../drawing/shape_label.dart';

/// Renders [AngleSeries]: the two arms, the arc between them (a small square
/// for a right angle) and the size of the angle.
class AngleSeriesRenderer extends SeriesRenderer {
  /// Creates an angle renderer.
  const AngleSeriesRenderer();

  static EllipseArc _arc(SampledAngleSeries sampled) {
    final start = (sampled.point1 - sampled.vertex).direction;
    final end = (sampled.point2 - sampled.vertex).direction;
    return EllipseArc(
      sampled.vertex,
      sampled.radius,
      sampled.radius,
      start: start,
      sweep: wrapAngle(end - start),
    );
  }

  /// The arms, and the square of a right angle or else the arc.
  static ({List<MappedRun> lines, EllipseArc? arc}) _parts(
    SampledAngleSeries sampled,
    PlotRenderContext ctx,
  ) {
    MappedRun line(List<Offset> points) => mapWorldPolygon(
      points,
      ctx: ctx,
      yAxis: sampled.source.yAxis,
      closed: false,
    );

    final arc = _arc(sampled);
    final isRight = (arc.sweep.abs() - math.pi / 2).abs() < 1e-6;
    final side = isRight ? math.sqrt1_2 : 1;
    final from =
        sampled.vertex + (arc.at(0) - sampled.vertex) * side.toDouble();
    final to = sampled.vertex + (arc.at(1) - sampled.vertex) * side.toDouble();
    return (
      lines: [
        if ((sampled.source as AngleSeries).showArms)
          line([sampled.point1, sampled.vertex, sampled.point2]),
        if (isRight) line([from, from + to - sampled.vertex, to]),
      ],
      arc: isRight || arc.sweep.abs() < 1e-12 ? null : arc,
    );
  }

  /// Paints the angle onto [canvas].
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledAngleSeries || !sampled.isDefined) return;
    final series = sampled.source as AngleSeries;
    final (:lines, :arc) = _parts(sampled, ctx);
    final path = pathFromRuns(lines);
    if (arc != null) path.addPath(arc.path(ctx, series.yAxis), Offset.zero);
    paintShape(
      canvas,
      ctx,
      path,
      style: series.style,
      color: color,
      filled: false,
    );
    final text = _text(sampled, series, ctx.config.localizations);
    if (text.isEmpty) return;
    // Just outside the arc, halfway between the arms.
    final middle = ctx.worldToCanvas(_arc(sampled).at(0.5), series.yAxis);
    paintShapeText(
      canvas,
      ctx,
      series,
      color,
      text,
      middle,
      middle - ctx.worldToCanvas(sampled.vertex, series.yAxis),
    );
  }

  /// The label, the size, or both, as in `α = 45°`.
  static String _text(
    SampledAngleSeries sampled,
    AngleSeries series,
    PlotLocalizations words,
  ) {
    final size = PlotGeometry.angle(
      sampled.point1,
      sampled.vertex,
      sampled.point2,
    );
    final measured = switch (series.measure) {
      null => null,
      AngleUnit.degrees =>
        '${PlotNumberFormatter.formatRounded(size * 180 / math.pi, decimals: 1)}°',
      AngleUnit.radians => '${PlotNumberFormatter.formatRounded(size)} rad',
      AngleUnit.degreesMinutesSeconds => PlotNumberFormatter.formatDms(
        size * 180 / math.pi,
      ),
    };
    return [
      if (series.showLabel) ?series.label,
      if (measured != null) words.localizeNumber(measured),
    ].join(' = ');
  }

  /// Returns the nearest point on the arc or on either visible arm.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledAngleSeries || !sampled.isDefined) return null;
    final (:lines, :arc) = _parts(sampled, ctx);
    return closestOf([
      for (final line in lines)
        snapToWorldPolyline(
          canvasPosition: canvasPosition,
          worldPoints: line.world,
          canvasPoints: line.canvas,
          series: sampled.source,
        ),
      if (arc != null)
        nearestOnWorldCurve(
          canvasPosition,
          arc.at,
          ctx: ctx,
          series: sampled.source,
        ),
    ]);
  }
}
