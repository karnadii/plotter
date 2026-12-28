import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../frame/plot_frame.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../../core/constants.dart';
import '../../core/enums.dart';
import '../drawing/contour_grid.dart';

/// Renders [ImplicitSeries] as a marching-squares isoline for `=` and a
/// shaded region for the inequality operators.
class ImplicitSeriesRenderer extends SeriesRenderer {
  final _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  final _fillPaint = Paint()..style = PaintingStyle.fill;

  /// Builds the implicit contour/shading path and paints it onto [canvas],
  /// picking fill vs. outline based on the sampled comparison operator.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledImplicitSeries) {
      assert(false, 'ImplicitSeriesRenderer received invalid series: $sampled');
      return;
    }

    final series = sampled.source as ImplicitSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final lineWidth = style?.lineWidth ?? ctx.config.theme.lineWidth;

    if (opacity <= 0) return;

    _linePaint
      ..strokeWidth = lineWidth
      ..color = PlotConstants.applyOpacity(color, opacity);

    final grid = ContourGrid.of(ctx, sampled.grid, series.yAxis);
    final operator = sampled.operator;
    final isEquation = operator == ImplicitOperator.equals;

    if (!isEquation) {
      // SeriesStyle fill overrides are optional: the default is a 15% wash of
      // the series color.
      _fillPaint.color = PlotConstants.applyOpacity(
        style?.fillColor ?? color,
        (style?.fillOpacity ?? 0.15) * opacity,
      );
      final below =
          operator == ImplicitOperator.less ||
          operator == ImplicitOperator.lessEqual;
      canvas.drawPath(
        below ? grid.regionPath(upper: 0) : grid.regionPath(lower: 0),
        _fillPaint,
      );
    }

    // A strict inequality excludes its boundary, which a dashed line shows by
    // convention. A region can end at a jump, but an equation has no solution
    // there.
    strokeContourLines(
      canvas,
      grid.linesAt(0, skipJumps: isEquation),
      _linePaint,
      style?.dashPattern ?? (operator.isStrict ? const [4.0, 4.0] : null),
    );
  }
}
