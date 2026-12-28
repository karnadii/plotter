// Instance projection helpers extracted from PlotRenderContext to keep the
// part file under the 18 KB ceiling. Part of the same library.
part of 'plot_render_context.dart';

double _mapXSlow(PlotRenderContext ctx, double x) {
  // Non-finite inputs or ranges (degenerate viewport, NaN samples)
  // would otherwise produce NaN canvas coordinates that poison paths.
  if (ctx._dataWidth <= 0 ||
      ctx._adjustedXRange.abs() < _PlotRenderContextMath.epsilon ||
      !x.isFinite ||
      !ctx._adjustedXRange.isFinite ||
      !ctx._adjustedXMin.isFinite) {
    return ctx._padLeft;
  }
  final double mappedX = ctx.config.scale.xScale == ScaleType.logarithmic
      ? _PlotRenderContextMath.logSafe(x)
      : x;
  return ctx._padLeft +
      ((mappedX - ctx._adjustedXMin) / ctx._adjustedXRange) * ctx._dataWidth;
}

double _mapYSlow(PlotRenderContext ctx, double y) {
  if (ctx._dataHeight <= 0 ||
      ctx._adjustedYRange.abs() < _PlotRenderContextMath.epsilon ||
      !y.isFinite ||
      !ctx._adjustedYRange.isFinite ||
      !ctx._adjustedYMin.isFinite) {
    return ctx._padTop;
  }
  final double mappedY = ctx.config.scale.yScale == ScaleType.logarithmic
      ? _PlotRenderContextMath.logSafe(y)
      : y;
  return ctx._padTop +
      ctx._dataHeight -
      ((mappedY - ctx._adjustedYMin) / ctx._adjustedYRange) * ctx._dataHeight;
}

({double sx, double sy, double tx, double ty})? _affineFrom(
  PlotRenderContext ctx,
  PlotRenderContext from,
) {
  if (!ctx._fastX || !ctx._fastY || !from._fastX || !from._fastY) return null;
  if (from._xScale == 0 || from._yScale == 0) return null;
  final sx = ctx._xScale / from._xScale;
  final sy = ctx._yScale / from._yScale;
  if (!sx.isFinite || !sy.isFinite || sx <= 0 || sy <= 0) return null;
  return (
    sx: sx,
    sy: sy,
    tx: ctx._xBase - sx * from._xBase,
    ty: ctx._yBase - sy * from._yBase,
  );
}

double _unmapX(PlotRenderContext ctx, double canvasX) {
  if (ctx._dataWidth <= 0) return ctx._adjustedXMin;
  final double val =
      ((canvasX - ctx._padLeft) / ctx._dataWidth) * ctx._adjustedXRange +
      ctx._adjustedXMin;
  if (ctx.config.scale.xScale == ScaleType.logarithmic) {
    return Transforms.pow10(val);
  }
  return val;
}

double _unmapY(PlotRenderContext ctx, double canvasY) {
  if (ctx._dataHeight <= 0) return ctx._adjustedYMin;
  final double val =
      ((ctx._canvasHeightMinusPadBottom - canvasY) / ctx._dataHeight) *
          ctx._adjustedYRange +
      ctx._adjustedYMin;
  if (ctx.config.scale.yScale == ScaleType.logarithmic) {
    return Transforms.pow10(val);
  }
  return val;
}

double _mapYToCanvasForRightAxis(PlotRenderContext ctx, double y) {
  if (!ctx._rightAxisUsable || !y.isFinite || ctx._dataHeight <= 0) {
    return ctx._padTop;
  }
  final mappedY = ctx.config.scale.yScale == ScaleType.logarithmic
      ? _PlotRenderContextMath.logSafe(y)
      : y;
  return ctx._padTop +
      ctx._dataHeight -
      ((mappedY - ctx._rightAdjustedMin) / ctx._rightAdjustedRange) *
          ctx._dataHeight;
}

double _mapCanvasToYForRightAxis(PlotRenderContext ctx, double canvasY) {
  if (!ctx._rightAxisUsable || ctx._dataHeight <= 0) {
    final rya = ctx.config.rightYAxis!;
    return (rya.yMin + rya.yMax) / 2;
  }
  final mappedY =
      ((ctx._canvasHeightMinusPadBottom - canvasY) / ctx._dataHeight) *
          ctx._rightAdjustedRange +
      ctx._rightAdjustedMin;
  return ctx.config.scale.yScale == ScaleType.logarithmic
      ? Transforms.pow10(mappedY)
      : mappedY;
}
