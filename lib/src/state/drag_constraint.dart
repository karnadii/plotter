import 'dart:ui';

import '../config/drag_mode.dart';
import '../config/draggable_point.dart';
import '../core/enums.dart';
import '../rendering/grid/grid_renderer.dart';
import '../rendering/plot_render_context.dart';

/// How near the pointer has to be to something, in logical pixels, for a point
/// to jump to it.
const double _snapDistance = 10;

/// The data coordinates of the draggable [point] when the pointer is at [cursor]
/// on the canvas, and [current] when nothing says where to go.
///
/// Its [DraggablePoint.dragMode] comes first, then its
/// [DraggablePoint.snapMode]: [nearestOnSeries] finds the place on the series
/// that it slides along, and [nearestObject] a place on any series next to the
/// pointer.
Offset resolveDrag(
  PlotRenderContext ctx,
  DraggablePoint point, {
  required Offset cursor,
  required Offset current,
  required Offset? Function() nearestOnSeries,
  required Offset? Function() nearestObject,
}) {
  final free = ctx.canvasToWorld(cursor);
  if (point.dragMode == DragMode.alongSeries) {
    return nearestOnSeries() ?? current;
  }
  final constrained = switch (point.dragMode) {
    DragMode.horizontal => Offset(free.dx, current.dy),
    DragMode.vertical => Offset(current.dx, free.dy),
    _ => free,
  };
  if (point.snapMode == DragSnapMode.off) return constrained;

  if (point.dragMode == DragMode.free) {
    return snapPoint(
      ctx,
      free,
      point.snapMode,
      withMinor: point.snapToMinorGrid,
      nearestObject: nearestObject,
    );
  }
  final grid = GridPoints(ctx, withMinor: point.snapToMinorGrid);
  final line = point.dragMode == DragMode.horizontal
      ? Offset(grid.nearestX(free.dx) ?? free.dx, current.dy)
      : Offset(current.dx, grid.nearestY(free.dy) ?? free.dy);
  return point.snapMode == DragSnapMode.lockToGrid ||
          _isNear(ctx, line, constrained)
      ? line
      : constrained;
}

/// The data point [world], or the place next to it that [mode] looks for.
Offset snapPoint(
  PlotRenderContext ctx,
  Offset world,
  DragSnapMode mode, {
  required bool withMinor,
  required Offset? Function() nearestObject,
}) {
  if (mode == DragSnapMode.off) return world;
  if (mode == DragSnapMode.automatic) {
    final object = nearestObject();
    if (object != null && _isNear(ctx, object, world)) return object;
  }
  final crossing = GridPoints(ctx, withMinor: withMinor).nearest(world);
  return crossing != null &&
          (mode == DragSnapMode.lockToGrid || _isNear(ctx, crossing, world))
      ? crossing
      : world;
}

bool _isNear(PlotRenderContext ctx, Offset a, Offset b) =>
    (ctx.worldToCanvas(a) - ctx.worldToCanvas(b)).distance <= _snapDistance;

/// The data point one step of the keyboard away from [current], [sideways] and
/// [up] being -1, 0 or 1, or null when that is out of view.
///
/// On a linear axis the steps are round numbers: a tenth of the distance between
/// two grid lines, or a hundredth when [isFine]. On a logarithmic one they are
/// ten pixels, or one.
Offset? stepFrom(
  PlotRenderContext ctx,
  Offset current, {
  required int sideways,
  required int up,
  required bool isFine,
  YAxisSide side = YAxisSide.left,
}) {
  final at = Offset(ctx.mapX(current.dx), ctx.mapYForAxis(current.dy, side));
  final pixels = isFine ? 1.0 : 10.0;
  double next(double value, int by, double spacing) {
    final step = spacing / (isFine ? 100 : 10);
    // The next multiple of the step. A value that is one already, but for the
    // last digits, goes on to the one after it.
    final steps = value / step;
    final from = (steps - steps.roundToDouble()).abs() < 1e-6
        ? steps.roundToDouble()
        : by > 0
        ? steps.floorToDouble()
        : steps.ceilToDouble();
    // Without the last digits, which are only noise from the multiplication.
    return double.parse(((from + by) * step).toStringAsPrecision(12));
  }

  final scale = ctx.config.scale;
  final target = Offset(
    sideways == 0
        ? current.dx
        : scale.xScale == ScaleType.linear
        ? next(current.dx, sideways, ctx.xGridSpacing)
        : ctx.unmapX(at.dx + sideways * pixels),
    up == 0
        ? current.dy
        : scale.yScale == ScaleType.linear && side == YAxisSide.left
        ? next(current.dy, up, ctx.yGridSpacing)
        : ctx.unmapYForAxis(at.dy - up * pixels, side),
  );
  final canvas = Offset(ctx.mapX(target.dx), ctx.mapYForAxis(target.dy, side));
  return canvas.isFinite && ctx.dataRect.inflate(1).contains(canvas)
      ? target
      : null;
}
