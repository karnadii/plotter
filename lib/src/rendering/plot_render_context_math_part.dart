// Static math helpers extracted from PlotRenderContext to keep the part file
// under the 18 KB ceiling. Part of the same library.
part of 'plot_render_context.dart';

/// Namespace for the static projection math used by [PlotRenderContext].
/// Pure structural extraction of the former private static members.
class _PlotRenderContextMath {
  /// First half of [create]. Produces the linear-projected bounds
  /// (aspect-locked, zoom/pan-adjusted) and the grid spacing. These
  /// values are scale-independent — they describe the "data" view.
  /// Cached implicitly by the call site (the outer `ListenableBuilder` in
  /// `Plot` rebuilds only on config/viewport/size changes), so this
  /// function runs at most once per (config, viewport, size) triple.
  /// Whether both axes use the same number of pixels per unit.
  ///
  /// A date axis counts milliseconds, so locking it against numbers would
  /// squeeze the data into a flat line; the setting is ignored there. Rings,
  /// spokes and 30° lines are only true with equal units, so the polar and
  /// isometric grids always lock.
  static bool _locksAspectRatio(ResolvedConfig config) {
    if (config.scale.xAxisType != config.scale.yAxisType) return false;
    return (config.viewport.lockAspectRatio ?? true) ||
        config.grid is PolarGrid ||
        config.grid is IsometricGrid;
  }

  static _LinearProjection computeLinear(
    ResolvedConfig config,
    PanZoom panZoom,
    Size size,
  ) {
    final p = config.padding;
    final dataRect = Rect.fromLTWH(
      p.left,
      p.top,
      size.width - p.horizontal,
      size.height - p.vertical,
    );

    final adjusted = PlotRenderContext.adjustForAspectRatio(
      config.viewport.xMin,
      config.viewport.xMax,
      config.viewport.yMin,
      config.viewport.yMax,
      dataRect.width,
      dataRect.height,
      _locksAspectRatio(config),
      config.scale.xScale,
      config.scale.yScale,
    );
    double minX = adjusted.minX;
    double maxX = adjusted.maxX;
    double minY = adjusted.minY;
    double maxY = adjusted.maxY;

    final xAdjusted = Transforms.applyZoomPan(
      minX,
      maxX,
      panZoom.zoom,
      panZoom.panX,
    );
    final yAdjusted = Transforms.applyZoomPan(
      minY,
      maxY,
      panZoom.zoom,
      panZoom.panY,
    );

    final xRange = ViewportRange(xAdjusted.min, xAdjusted.max);
    final yRange = ViewportRange(yAdjusted.min, yAdjusted.max);

    final bool xIsLog = config.scale.xScale == ScaleType.logarithmic;
    final bool yIsLog = config.scale.yScale == ScaleType.logarithmic;

    final bool xHasStep = config.xAxis.step != null;
    final bool yHasStep = config.yAxis.step != null;

    // Log axes need decade-based spacing (1, 10, 100, …) rather than
    // the linear 1/2/5×10ⁿ ladder. The visible range is in linear
    // space here, so clamp the bounds to a positive floor before
    // taking log10 so a user-supplied `xMin ≤ 0` doesn't produce a
    // garbage range.
    const double kLogClampMin = 1e-300;
    final engine = config.chromeConfig;

    // Log zoom/pan happens in exponent space (applyLogTransform), NOT in
    // the world space of xAdjusted. Derive grid spacing from the same
    // log-space bounds the renderer uses; otherwise zooming out makes the
    // decade span enormous and every decade gridline vanishes.
    final xLogBounds = _zoomedLogBounds(
      config.viewport.xMin,
      config.viewport.xMax,
      panZoom.zoom,
      panZoom.panX,
    );
    final yLogBounds = _zoomedLogBounds(
      config.viewport.yMin,
      config.viewport.yMax,
      panZoom.zoom,
      panZoom.panY,
    );
    final double xLogLo = Transforms.pow10(xLogBounds.min) < kLogClampMin
        ? kLogClampMin
        : Transforms.pow10(xLogBounds.min);
    final double yLogLo = Transforms.pow10(yLogBounds.min) < kLogClampMin
        ? kLogClampMin
        : Transforms.pow10(yLogBounds.min);

    final xPi =
        !xIsLog &&
        config.scale.xAxisType == AxisType.numerical &&
        config.xAxis.usePiLabels;
    final yPi =
        !yIsLog &&
        config.scale.yAxisType == AxisType.numerical &&
        config.yAxis.usePiLabels;

    double xGridSpacing = xIsLog && !xHasStep
        ? GridSpacingCalculator.calculateLogDecadeSpacing(
            xLogLo,
            Transforms.pow10(xLogBounds.max),
            pixelLength: dataRect.width,
          )
        : resolveAxisStep(
            engine,
            config.xAxis,
            config.scale.xAxisType,
            xRange.range,
            dataRect.width,
            dataRect.shortestSide,
          );
    double yGridSpacing = yIsLog && !yHasStep
        ? GridSpacingCalculator.calculateLogDecadeSpacing(
            yLogLo,
            Transforms.pow10(yLogBounds.max),
            pixelLength: dataRect.height,
          )
        : resolveAxisStep(
            engine,
            config.yAxis,
            config.scale.yAxisType,
            yRange.range,
            dataRect.height,
            dataRect.shortestSide,
          );

    // The engine computes each axis independently. On aspect-locked linear
    // plots, unify the two steps so grid cells stay square —
    // the adaptive small-canvas fallback can otherwise pick different ladders
    // per axis on non-square canvases. Skip unification when only one axis uses π.
    if (!xHasStep &&
        !yHasStep &&
        !xIsLog &&
        !yIsLog &&
        xPi == yPi &&
        _locksAspectRatio(config) &&
        config.scale.xAxisType == AxisType.numerical &&
        config.scale.yAxisType == AxisType.numerical) {
      final ratio = xGridSpacing > 0 && yGridSpacing > 0
          ? xGridSpacing / yGridSpacing
          : 1.0;
      if (ratio >= 0.1 && ratio <= 10.0) {
        final locked = math.max(xGridSpacing, yGridSpacing);
        xGridSpacing = locked;
        yGridSpacing = locked;
      }
    }

    return _LinearProjection(
      dataRect: dataRect,
      adjustedXMin: xAdjusted.min,
      adjustedXMax: xAdjusted.max,
      adjustedYMin: yAdjusted.min,
      adjustedYMax: yAdjusted.max,
      xGridSpacing: xGridSpacing,
      yGridSpacing: yGridSpacing,
      padLeft: p.left,
      padTop: p.top,
      canvasHeightMinusPadBottom: size.height - p.bottom,
      dataWidth: dataRect.width,
      dataHeight: dataRect.height,
    );
  }

  /// Second half of [create]. Given the linear projection, returns the
  /// final canvas-space mapping for X and Y. For linear scale, this
  /// reuses the linear-projected bounds (no extra work). For log
  /// scale, it re-derives the mapping after applying `_logSafe` to
  /// the raw config viewport bounds.
  static _LogMapping applyLogTransform(
    _LinearProjection lin,
    ResolvedConfig config,
    PanZoom panZoom,
  ) {
    final xIsLog = config.scale.xScale == ScaleType.logarithmic;
    final yIsLog = config.scale.yScale == ScaleType.logarithmic;

    if (!xIsLog && !yIsLog) {
      return _LogMapping(
        mappedXMin: lin.adjustedXMin,
        mappedXRange: lin.adjustedXMax - lin.adjustedXMin,
        mappedYMin: lin.adjustedYMin,
        mappedYRange: lin.adjustedYMax - lin.adjustedYMin,
      );
    }

    final double mappedXMin;
    final double mappedXRange;
    if (xIsLog) {
      final logBounds = _zoomedLogBounds(
        config.viewport.xMin,
        config.viewport.xMax,
        panZoom.zoom,
        panZoom.panX,
      );
      mappedXMin = logBounds.min;
      mappedXRange = logBounds.max - logBounds.min;
    } else {
      mappedXMin = lin.adjustedXMin;
      mappedXRange = lin.adjustedXMax - lin.adjustedXMin;
    }

    final double mappedYMin;
    final double mappedYRange;
    if (yIsLog) {
      final logBounds = _zoomedLogBounds(
        config.viewport.yMin,
        config.viewport.yMax,
        panZoom.zoom,
        panZoom.panY,
      );
      mappedYMin = logBounds.min;
      mappedYRange = logBounds.max - logBounds.min;
    } else {
      mappedYMin = lin.adjustedYMin;
      mappedYRange = lin.adjustedYMax - lin.adjustedYMin;
    }

    return _LogMapping(
      mappedXMin: mappedXMin,
      mappedXRange: mappedXRange,
      mappedYMin: mappedYMin,
      mappedYRange: mappedYRange,
    );
  }

  /// Visible exponents of a log axis whose viewport runs from [min] to [max].
  static ({double min, double max}) _zoomedLogBounds(
    double min,
    double max,
    double zoom,
    double pan,
  ) {
    final bounds = Transforms.logBounds(min, max);
    return Transforms.applyZoomPan(bounds.min, bounds.max, zoom, pan);
  }

  // Returns log10(v) for v > 0. For non-positive v, clamps to a sentinel
  // value (-230) that maps to the far edge of the visible range. The clamp
  // sentinel is shared across all non-positive values in a single render
  // pass, so they cluster on a single tick rather than scatter. Callers that
  // need finer control (e.g. filtering out non-positive samples before
  // plotting) should do so in their series factory.
  // Note: a warning for non-positive log-scale bounds is emitted once at
  // config-update time in ViewportManager.updateConfig, not here, to avoid
  // firing inside the hot sampling loop.
  static double logSafe(double v) {
    if (v <= 0) return -230.0;
    return Transforms.log10(v);
  }

  static const double epsilon = 1e-12;

  static bool isZeroRange(double range) => range.abs() < epsilon;

  /// Mapped minimum and span of the right axis for the visible window, or NaN
  /// when there is no usable right axis.
  ///
  /// The right axis is a fixed linear image of the left one. Zoom and pan
  /// therefore move both by the same number of pixels: a pan offset is given
  /// in left-axis units and is scaled by the ratio of the two spans here.
  static ({double min, double range}) rightProjection(
    ResolvedConfig config,
    PanZoom panZoom,
    _LogMapping left,
  ) {
    const none = (min: double.nan, range: double.nan);
    final axis = config.rightYAxis;
    if (axis == null || !isUsableZoom(panZoom.zoom)) return none;
    var lo = axis.yMin;
    var hi = axis.yMax;
    if (config.scale.yScale == ScaleType.logarithmic) {
      final bounds = Transforms.logBounds(lo, hi);
      lo = bounds.min;
      hi = bounds.max;
    }
    final range = (hi - lo) / panZoom.zoom;
    final leftRange = left.mappedYRange;
    final pan = isZeroRange(leftRange) || !leftRange.isFinite
        ? 0.0
        : panZoom.panY * range / leftRange;
    return (min: (lo + hi) / 2 - range / 2 + pan, range: range);
  }
}
