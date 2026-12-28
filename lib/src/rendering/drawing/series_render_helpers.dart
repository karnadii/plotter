/// Shared rendering helpers extracted from the per-series renderers.
///
/// Every helper here is behavior-identical to the inline code it replaced;
/// call sites delegate rather than re-deriving the same math.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/enums.dart';
import '../../series/plot_series.dart';
import '../../frame/sampled_curve.dart';
import '../../series/snap_result.dart';
import '../plot_render_context.dart';

/// Snaps [canvasPosition] to the nearest point on [curve], returning a
/// [SnapResult] for [series] or `null` when nothing is within [maxDistance].
///
/// Shared by [FunctionSeriesRenderer], [ParametricSeriesRenderer], and the
/// `rExpressions` branch of [PolarSeriesRenderer] (all three ran the same
/// find-nearest → remap → wrap sequence).
SnapResult? snapSampledCurve({
  required Offset canvasPosition,
  required SampledCurve curve,
  required PlotRenderContext ctx,
  required PlotSeries series,
  required YAxisSide yAxis,
  double maxDistance = PlotConstants.maxCurveSnapDistance,
}) {
  final nearest = curve.findNearest(
    canvasPosition,
    ctx,
    yAxis,
    maxDistance: maxDistance,
  );
  if (nearest == null) return null;
  final cx = ctx.mapX(nearest.x);
  final cy = ctx.mapYForAxis(nearest.y, yAxis);
  return SnapResult(
    x: nearest.x,
    y: nearest.y,
    pixelDistance: (Offset(cx, cy) - canvasPosition).distance,
    series: series,
  );
}

/// Draws a two-wing arrowhead at [tip] pointing along [angle] (canvas space).
///
/// Shared by [VectorSeriesRenderer] and [VectorFieldSeriesRenderer] (same
/// 0.85π splay on both wings).
void drawArrowhead(
  Canvas canvas,
  Offset tip,
  double angle,
  double arrowLen,
  Paint paint,
) {
  final angle1 = angle + math.pi * 0.85;
  final angle2 = angle - math.pi * 0.85;
  final p1 =
      tip + Offset(math.cos(angle1) * arrowLen, math.sin(angle1) * arrowLen);
  final p2 =
      tip + Offset(math.cos(angle2) * arrowLen, math.sin(angle2) * arrowLen);
  canvas.drawLine(tip, p1, paint);
  canvas.drawLine(tip, p2, paint);
}

/// Converts polar `(theta, r)` to Cartesian `(x, y)`.
///
/// Shared by the points paths of [PolarSeriesRenderer] (render + snap).
({double x, double y}) polarToCartesian(double theta, double r) =>
    (x: r * math.cos(theta), y: r * math.sin(theta));
