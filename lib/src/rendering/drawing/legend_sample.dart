import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/contrast.dart';
import '../../core/enums.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../../style/legend_style.dart';
import 'path_utils.dart';
import 'point_shape_painter.dart';

// What the legend shows of a series, on the screen and in a picture.

/// The width of a color scale in the legend.
const legendScaleWidth = 120.0;

/// The colors of a series that stand for numbers, from the least to the most.
typedef LegendColorScale = ({List<Color> colors, double min, double max});

/// The color scale of [series], or null when it has none or nothing to show.
///
/// [frame] knows the least and the largest number where the series leaves them
/// open.
LegendColorScale? legendScaleOf(PlotSeries series, PlotFrame? frame) {
  final sampled = frame?.series
      .where((sampled) => sampled.source == series)
      .firstOrNull;
  final (colors, min, max) = switch (series) {
    HeatmapSeries() => (
      series.colors ?? PlotConstants.defaultHeatmapColors,
      sampled is SampledHeatmapSeries ? sampled.minZ : series.minZ,
      sampled is SampledHeatmapSeries ? sampled.maxZ : series.maxZ,
    ),
    VectorFieldSeries(:final magnitudeColors?) => (
      magnitudeColors,
      series.minMagnitude ??
          (sampled is SampledVectorFieldSeries
              ? sampled.computedMinMagnitude
              : null) ??
          0.0,
      series.maxMagnitude ??
          (sampled is SampledVectorFieldSeries
              ? sampled.computedMaxMagnitude
              : null) ??
          1.0,
    ),
    _ => (const <Color>[], null, null),
  };
  if (colors.isEmpty || min == null || max == null || max <= min) return null;
  return (
    colors: colors.length == 1 ? [colors.single, colors.single] : colors,
    min: min,
    max: max,
  );
}

/// The width that the samples of [series] need, as a dashed line has to be
/// longer than a patch of color.
double legendSampleWidth(Iterable<PlotSeries> series, LegendStyle style) =>
    series.any((s) => _dashesOf(s) != null)
    ? math.max(20, style.swatchSize)
    : style.swatchSize;

/// Draws the dashes, the marker or the color of [series] in the middle of [area],
/// so that two of them can be told apart without their colors.
///
/// A [color] that can't be seen on the legend gets an [outline].
void paintLegendSample(
  Canvas canvas,
  Rect area,
  PlotSeries series,
  Color color,
  LegendStyle style, {
  required Color outline,
}) {
  final edge = contrastRatio(color, style.backgroundColor) < 1.5
      ? (Paint()
          ..style = PaintingStyle.stroke
          ..color = outline.withValues(alpha: 0.5))
      : null;
  final paint = Paint()..color = color;
  if (_dashesOf(series) case final dashes?) {
    _paintDashes(canvas, area, dashes, paint, edge);
    return;
  }
  if (_markerOf(series) case final shape?) {
    final radius = style.swatchSize / 2;
    drawPointShape(canvas, area.center, radius, paint, shape: shape);
    if (edge != null) {
      drawPointShape(canvas, area.center, radius, edge, shape: shape);
    }
    return;
  }
  final patch = RRect.fromRectAndRadius(
    Rect.fromCenter(
      center: area.center,
      width: style.swatchSize,
      height: style.swatchSize,
    ),
    Radius.circular(style.swatchBorderRadius),
  );
  canvas.drawRRect(patch, paint);
  if (edge != null) canvas.drawRRect(patch.deflate(0.5), edge);
}

List<double>? _dashesOf(PlotSeries series) {
  final pattern = series.style?.dashPattern
      ?.where((length) => length.isFinite && length > 0)
      .toList();
  return pattern == null || pattern.isEmpty ? null : pattern;
}

/// The marker of a series that is drawn as single points.
PointShape? _markerOf(PlotSeries series) => switch (series) {
  PointSeries() ||
  ComplexPointSeries() ||
  DotPlotSeries() ||
  DataSeries(showLines: false, filled: false) => series.style?.pointShape,
  _ => null,
};

/// At least two rounds of the pattern, made smaller where they don't fit.
void _paintDashes(
  Canvas canvas,
  Rect area,
  List<double> dashes,
  Paint paint,
  Paint? edge,
) {
  final round =
      dashes.fold(0.0, (sum, part) => sum + part) *
      (dashes.length.isOdd ? 2 : 1);
  final line = dashPath(
    Path()
      ..moveTo(area.left, area.center.dy)
      ..lineTo(area.right, area.center.dy),
    dashes,
    scale: math.min(1, area.width / (2 * round)),
  );
  if (edge != null) canvas.drawPath(line, edge..strokeWidth = 4.5);
  canvas.drawPath(
    line,
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3,
  );
}
