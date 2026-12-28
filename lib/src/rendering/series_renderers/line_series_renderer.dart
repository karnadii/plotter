import 'package:material_ui/material_ui.dart';

import '../../core/plot_number_formatter.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../../series/series_style.dart';
import '../drawing/geometry_helpers.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../drawing/shape_label.dart';

/// Renders everything straight: [SegmentSeries] from end to end, [LineSeries]
/// and [RaySeries] up to the edge of the plot.
class LineSeriesRenderer extends SeriesRenderer {
  /// Creates a renderer for segments, lines and rays.
  const LineSeriesRenderer();

  /// The part of the line that is drawn, or `null` when there is none.
  static MappedRun? _visible(SampledSeries sampled, PlotRenderContext ctx) {
    if (!sampled.isDefined) return null;
    final yAxis = sampled.source.yAxis;
    final ends = switch (sampled) {
      SampledSegmentSeries(:final start, :final end) => (start, end),
      SampledLineSeries(:final point1, :final point2) => _toEdge(
        ctx,
        yAxis,
        point1,
        point2 - point1,
      ),
      SampledRaySeries(:final origin, :final direction) => _toEdge(
        ctx,
        yAxis,
        origin,
        direction,
        isRay: true,
      ),
      _ => null,
    };
    // A segment without a length would leave a round dot.
    if (ends == null || ends.$1 == ends.$2) return null;
    return mapWorldPolygon(
      [ends.$1, ends.$2],
      ctx: ctx,
      yAxis: yAxis,
      closed: false,
    );
  }

  static (Offset, Offset)? _toEdge(
    PlotRenderContext ctx,
    YAxisSide yAxis,
    Offset start,
    Offset direction, {
    bool isRay = false,
  }) {
    final view = worldRectForContext(ctx, yAxis);
    if (view == null) return null;
    final clip = clipLineToWorldRect(
      start,
      direction,
      view,
      tMin: isRay ? 0 : double.negativeInfinity,
    );
    return clip == null || clip.tEnd <= clip.tStart
        ? null
        : (start + direction * clip.tStart, start + direction * clip.tEnd);
  }

  /// Draws the line with its arrowheads, slope triangle and label.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    final line = _visible(sampled, ctx);
    if (line == null) return;
    final series = sampled.source as ShapeSeries;
    final slope = switch (sampled) {
      SampledSegmentSeries(:final start, :final end)
          when series is SegmentSeries && series.showSlope =>
        (start, end),
      SampledLineSeries(:final point1, :final point2)
          when series is LineSeries && series.showSlope =>
        (point1, point2),
      _ => null,
    };
    if (slope != null) {
      _paintSlope(canvas, ctx, series, color, slope.$1, slope.$2);
    }
    paintShape(
      canvas,
      ctx,
      pathFromRuns([line]),
      style: series.style,
      color: color,
      filled: false,
    );
    paintShapeLabel(
      canvas,
      ctx,
      series,
      color,
      line.canvas,
      along: series is SegmentSeries ? 0.5 : 0.85,
    );
  }

  /// The triangle under the line from [from] to [to], with the length of its two
  /// legs.
  static void _paintSlope(
    Canvas canvas,
    PlotRenderContext ctx,
    ShapeSeries series,
    Color color,
    Offset from,
    Offset to,
  ) {
    final run = to.dx - from.dx;
    final rise = to.dy - from.dy;
    if (run == 0 || rise == 0) return;
    final corner = Offset(to.dx, from.dy);
    final lineWidth = series.style?.lineWidth ?? ctx.config.theme.lineWidth;
    final legs = mapWorldPolygon(
      [from, corner, to],
      ctx: ctx,
      yAxis: series.yAxis,
      closed: false,
    );
    paintShape(
      canvas,
      ctx,
      pathFromRuns([legs]),
      style: (series.style ?? const SeriesStyle()).copyWith(
        lineWidth: lineWidth / 2,
        dashPattern: const [4, 4],
        fillOpacity: 0.12,
        arrows: ArrowDirection.none,
      ),
      color: color,
      filled: true,
    );
    void write(double length, Offset middle, Offset out) => paintShapeText(
      canvas,
      ctx,
      series,
      color,
      ctx.config.localizations.localizeNumber(
        PlotNumberFormatter.formatRounded(length),
      ),
      ctx.worldToCanvas(middle, series.yAxis),
      out,
    );
    // Outside the triangle; the canvas goes down where the plot goes up.
    write(run, Offset.lerp(from, corner, 0.5)!, Offset(0, rise.sign));
    write(rise, Offset.lerp(corner, to, 0.5)!, Offset(run.sign, 0));
  }

  /// Returns the nearest point on the visible part of the line.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    final line = _visible(sampled, ctx);
    if (line == null) return null;
    return snapToWorldPolyline(
      canvasPosition: canvasPosition,
      worldPoints: line.world,
      canvasPoints: line.canvas,
      series: sampled.source,
    );
  }
}
