// Shared, engine-agnostic grid geometry for implicit / contour sampling.
//
// These helpers compute the padded evaluation window and the grid resolution.
// They are pure numeric math so the direct lane (which
// owns implicit/contour evaluation) and the batch field lanes share one
// definition of grid geometry.

import 'dart:math' as math;

import '../axis_span.dart';
import '../constants.dart';

int _scaledGridCount(int count, double scale) =>
    math.max(10, (count * scale).round());

/// Padded evaluation window and grid counts for an implicit / contour grid.
///
/// The viewport is over-drawn by [PlotConstants.overdrawRatio] so marching
/// squares has samples outside the visible area; an explicit resolution
/// override (range-validated in the series constructors) replaces the
/// pixel-only sizing and is clamped defensively to `[10, 600]`.
({AxisSpan x, AxisSpan y, int gridXCount, int gridYCount})
implicitGridGeometry({
  required AxisSpan x,
  required AxisSpan y,
  required double canvasWidth,
  required double canvasHeight,
  int? gridResolutionOverride,
  double stepScale = 1.0,
}) {
  final evalCanvasWidth = canvasWidth * (1.0 + 2 * PlotConstants.overdrawRatio);
  final evalCanvasHeight =
      canvasHeight * (1.0 + 2 * PlotConstants.overdrawRatio);

  // Progressive frames use a coarser grid; the settled frame that follows
  // restores the requested (or pixel-derived) resolution. Explicit overrides
  // are scaled too — they set resting quality, not an animation floor.
  // Because `stepScale` scales BOTH axes of a 2D grid, using `stepScale`
  // directly drops total cell count by `stepScale^2` (12% at 0.35), making
  // contours visibly polygonal mid-drag. Using `sqrt(stepScale)` per axis
  // targets ~`stepScale` total cells (~35%) — ~2x smoother while keeping
  // interactive drags well within budget.
  final scale = stepScale.isFinite && stepScale > 0 ? stepScale : 1.0;
  final axisScale = scale < 1.0 ? math.sqrt(scale) : scale;
  final override = gridResolutionOverride == null
      ? null
      : math.min(math.max(gridResolutionOverride, 10), 600);
  final gridXCount = _scaledGridCount(
    override ?? (evalCanvasWidth / 4.0).clamp(10.0, 300.0).round(),
    axisScale,
  );
  final gridYCount = _scaledGridCount(
    override ?? (evalCanvasHeight / 4.0).clamp(10.0, 300.0).round(),
    axisScale,
  );

  return (
    x: x.inflate(PlotConstants.overdrawRatio),
    y: y.inflate(PlotConstants.overdrawRatio),
    gridXCount: gridXCount,
    gridYCount: gridYCount,
  );
}
