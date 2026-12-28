/// Where the marks of a vector or slope field go.
library;

import 'dart:math' as math;
import 'dart:ui';

import '../../core/enums.dart';
import '../../core/grid_spacing_calculator.dart';
import '../../core/viewport_range.dart';
import '../plot_render_context.dart';

/// Grid of a vector or slope field for the visible window.
///
/// Marks sit on round world values, so panning does not make the field swim. On
/// a logarithmic axis they sit on round exponents, which spreads them as evenly
/// over the canvas as on a linear axis.
///
/// The sampler evaluates the field at [xs] and [ys] and the renderers scale
/// their marks to [cellPixels], so both always agree about the grid.
final class FieldGrid {
  const FieldGrid._({
    required this.xs,
    required this.ys,
    required this.stepX,
    required this.stepY,
    required this.cellPixels,
    required _AxisScale x,
    required _AxisScale y,
  }) : _x = x,
       _y = y;

  /// Builds the grid for a field on [yAxis] with about [resolution] marks along
  /// the longer side of the plot area.
  factory FieldGrid.of(
    PlotRenderContext ctx, {
    required YAxisSide yAxis,
    required int resolution,
  }) {
    final scale = ctx.config.scale;
    final width = ctx.dataRect.width;
    final height = ctx.dataRect.height;
    final longer = math.max(width, height);
    final usable = longer.isFinite && width > 0 && height > 0;
    final x = _AxisScale(ctx.xRange, scale.xScale, width);
    final y = _AxisScale(ctx.yRangeFor(yAxis), scale.yScale, height);
    final stepX = x.step(usable ? resolution * width / longer : resolution * 1);
    final stepY = y.step(
      usable ? resolution * height / longer : resolution * 1,
    );
    final cell = math.min(stepX * x.pixelsPerUnit, stepY * y.pixelsPerUnit);
    return FieldGrid._(
      xs: resolution <= 0 ? const [] : x.multiplesOf(stepX),
      ys: resolution <= 0 ? const [] : y.multiplesOf(stepY),
      stepX: stepX,
      stepY: stepY,
      cellPixels: cell.isFinite && cell > 0 ? cell : 0,
      x: x,
      y: y,
    );
  }

  /// World X of every column, ascending. The outermost columns can lie just
  /// outside the visible window.
  final List<double> xs;

  /// World Y of every row, ascending.
  final List<double> ys;

  /// Distance between two columns, in world units or decades of a log axis.
  final double stepX;

  /// Distance between two rows, in world units or decades of a log axis.
  final double stepY;

  /// Shorter side of one grid cell on the canvas, or zero when the canvas or
  /// the window has no size.
  final double cellPixels;

  final _AxisScale _x;
  final _AxisScale _y;

  /// Canvas direction and length of the world vector ([dx], [dy]) that starts
  /// at ([x], [y]).
  ///
  /// On a logarithmic axis this is the tangent at the start: the end point of a
  /// long vector could have no position there at all.
  Offset canvasDelta(double x, double y, double dx, double dy) =>
      Offset(dx * _x.pixelsPerWorld(x), -dy * _y.pixelsPerWorld(y));
}

/// One axis in the unit that is even on the canvas: world units on a linear
/// axis and decades on a logarithmic one.
final class _AxisScale {
  factory _AxisScale(ViewportRange range, ScaleType type, double pixels) {
    final log = type == ScaleType.logarithmic && range.min > 0;
    final min = log ? math.log(range.min) / math.ln10 : range.min;
    final max = log ? math.log(range.max) / math.ln10 : range.max;
    return _AxisScale._(log, min, max, pixels / (max - min));
  }

  const _AxisScale._(this.log, this.min, this.max, this.pixelsPerUnit);

  final bool log;
  final double min;
  final double max;
  final double pixelsPerUnit;

  double step(double targetCount) =>
      GridSpacingCalculator.calculateOptimalSpacing(
        max - min,
        pixelLength: targetCount,
        minPixelGap: 1,
      );

  List<double> multiplesOf(double step) {
    final first = (min / step).floorToDouble();
    final last = (max / step).ceilToDouble();
    // The step gives at most a few dozen marks. More means that the range is
    // too far from zero for a double to tell two marks apart.
    if (!first.isFinite || !last.isFinite || last - first > 200) {
      return const [];
    }
    return [
      for (var i = first; i <= last; i++)
        log ? math.pow(10.0, i * step).toDouble() : i * step,
    ];
  }

  double pixelsPerWorld(double value) =>
      log ? pixelsPerUnit / (value * math.ln10) : pixelsPerUnit;
}
