part of 'plot_render_context.dart';

/// Per-frame, fully-resolved rendering context for a [Plot].
///
/// Built once per paint via [PlotRenderContext.new] from a
/// [ResolvedConfig] and a [PanZoom]. Bundles together
/// every spatial and color projection a renderer might need
/// (canvas rect, world ranges, grid spacing, padding, axis
/// colors, and per-axis mappers) so renderers can be
/// straight-line code without re-doing the same math.
///
/// `PlotRenderContext` is also the cache key for
/// `CurveSampling`: a new context invalidates the sampling
/// cache, which is why it is created outside the
/// `ListenableBuilder` when possible.
final class PlotRenderContext implements PlotProjection {
  @override
  double get zoom => panZoom.zoom;

  /// Resolved style, viewport, scale, and axis configuration snapshot for this frame.
  final ResolvedConfig config;

  /// Current zoom/pan position used to derive world-to-canvas mappings.
  final PanZoom panZoom;

  /// Total canvas size in logical pixels (width, height).
  final Size size;

  /// Inner plotting area after applying plot padding, in canvas pixels.
  final Rect dataRect;

  /// World-space X range (min, max) after aspect-lock, zoom, and pan.
  final ViewportRange xRange;

  /// World-space Y range (min, max) after aspect-lock, zoom, and pan.
  final ViewportRange yRange;

  /// Spacing between major X-axis gridlines in world units.
  final double xGridSpacing;

  /// Spacing between major Y-axis gridlines in world units.
  final double yGridSpacing;

  final double _adjustedXMin;
  final double _adjustedXRange;
  final double _dataWidth;
  final double _adjustedYMin;
  final double _adjustedYRange;
  final double _dataHeight;
  final double _padLeft;
  final double _padTop;
  final double _canvasHeightMinusPadBottom;

  // Precomputed affine coefficients for the common linear-axis case. This
  // collapses mapX/mapY from five guard branches plus a scale-type check per
  // point into one multiply-add on dense curve draws. Non-finite inputs and
  // log axes fall back to the canonical guarded path.
  final bool _fastX;
  final double _xScale;
  final double _xBase;
  final bool _fastY;
  final double _yScale;
  final double _yBase;

  // Right-axis projection precomputed once per context. Without
  // these, a 1000-point right-axis series triggered 1000 identical
  // `math.log`-style recomputations of centerY / range / adjustedMin
  // / adjustedMax per paint. Storing them here collapses the inner
  // loop to a single division.
  final double _rightAdjustedMin;
  final double _rightAdjustedRange;
  final bool _rightAxisUsable;

  /// Canvas-projection X origin: log10 units on a log X axis, world units
  /// otherwise. Samplers use it to build log-aware walk domains.
  @internal
  double get projectionXMin => _adjustedXMin;

  /// Canvas-projection X width: decades on a log X axis, world units
  /// otherwise.
  @internal
  double get projectionXRange => _adjustedXRange;

  /// [x] as the reader sees it: a number in the notation of their language,
  /// with more decimals the closer they look, or a date on a date axis.
  String formatX(double x) => _textOn(
    config,
    x,
    type: config.scale.xAxisType,
    range: xRange,
    spacing: config.scale.xScale == ScaleType.linear ? xGridSpacing : null,
  );

  /// [y] as the reader sees it. See [formatX].
  String formatY(double y, {YAxisSide side = YAxisSide.left}) => _textOn(
    config,
    y,
    type: config.scale.yAxisType,
    range: yRangeFor(side),
    spacing: config.scale.yScale == ScaleType.linear && side == YAxisSide.left
        ? yGridSpacing
        : null,
  );

  /// The place ([x], [y]) as the reader sees it, such as `(1.5, -2)`.
  String formatPoint(double x, double y, {YAxisSide side = YAxisSide.left}) =>
      config.localizations.coordinates(
        isolateNumber(formatX(x)),
        isolateNumber(formatY(y, side: side)),
      );

  /// The width of the visible world space (log-transformed if scale is log).
  double get worldRangeX => _adjustedXRange;

  /// The height of the visible world space (log-transformed if scale is log).
  double get worldRangeY => _adjustedYRange;

  /// The true center of the X axis without pan (handles lockAspectRatio).
  double get worldCenterX => _adjustedXMin - panZoom.panX + _adjustedXRange / 2;

  /// The true center of the Y axis without pan (handles lockAspectRatio).
  double get worldCenterY => _adjustedYMin - panZoom.panY + _adjustedYRange / 2;

  /// Whether [dataRect] has positive width and height (i.e. is paintable).

  PlotRenderContext._({
    required this.config,
    required this.panZoom,
    required this.size,
    required this.dataRect,
    required this.xRange,
    required this.yRange,
    required this.xGridSpacing,
    required this.yGridSpacing,
    required double adjustedXMin,
    required double adjustedXRange,
    required double dataWidth,
    required double adjustedYMin,
    required double adjustedYRange,
    required double dataHeight,
    required double padLeft,
    required double padTop,
    required double canvasHeightMinusPadBottom,
    required ({double min, double range}) right,
  }) : _adjustedXMin = adjustedXMin,
       _adjustedXRange = adjustedXRange,
       _dataWidth = dataWidth,
       _adjustedYMin = adjustedYMin,
       _adjustedYRange = adjustedYRange,
       _dataHeight = dataHeight,
       _padLeft = padLeft,
       _padTop = padTop,
       _canvasHeightMinusPadBottom = canvasHeightMinusPadBottom,
       _fastX =
           dataWidth > 0 &&
           adjustedXRange.abs() >= _PlotRenderContextMath.epsilon &&
           adjustedXRange.isFinite &&
           adjustedXMin.isFinite &&
           config.scale.xScale != ScaleType.logarithmic,
       _xScale =
           adjustedXRange.abs() >= _PlotRenderContextMath.epsilon &&
               adjustedXRange.isFinite
           ? dataWidth / adjustedXRange
           : 0,
       _xBase =
           padLeft -
           (adjustedXRange.abs() >= _PlotRenderContextMath.epsilon &&
                   adjustedXRange.isFinite
               ? (dataWidth / adjustedXRange) * adjustedXMin
               : 0),
       _fastY =
           dataHeight > 0 &&
           adjustedYRange.abs() >= _PlotRenderContextMath.epsilon &&
           adjustedYRange.isFinite &&
           adjustedYMin.isFinite &&
           config.scale.yScale != ScaleType.logarithmic,
       _yScale =
           adjustedYRange.abs() >= _PlotRenderContextMath.epsilon &&
               adjustedYRange.isFinite
           ? -dataHeight / adjustedYRange
           : 0,
       _yBase =
           padTop +
           dataHeight -
           (adjustedYRange.abs() >= _PlotRenderContextMath.epsilon &&
                   adjustedYRange.isFinite
               ? (-dataHeight / adjustedYRange) * adjustedYMin
               : 0),
       // Precompute the right-axis projection bounds once.
       // `_rightAxisUsable` collapses the zero-range / zero-height
       // fast path into a single bool so the inner loop can early
       // out without re-testing.
       _rightAdjustedMin = right.min,
       _rightAdjustedRange = right.range,
       _rightAxisUsable =
           right.min.isFinite &&
           right.range.isFinite &&
           !_PlotRenderContextMath.isZeroRange(right.range);

  /// Builds a [PlotRenderContext] from [config], [panZoom], and canvas [size].
  ///
  /// Runs the linear-projection pass (aspect-lock, zoom/pan,
  /// grid spacing) and then the log transform pass when either axis
  /// is logarithmic. Call once per paint.
  factory PlotRenderContext(ResolvedConfig config, PanZoom panZoom, Size size) {
    final lin = _PlotRenderContextMath.computeLinear(config, panZoom, size);
    final mapping = _PlotRenderContextMath.applyLogTransform(
      lin,
      config,
      panZoom,
    );

    // Sampling, grid generation, and culling consume these world-space
    // ranges. On logarithmic axes the canvas mapping zooms and pans in
    // exponent space, so the visible world bounds must be derived from the
    // transformed mapping rather than from the linear pre-pass.
    final xRange = config.scale.xScale == ScaleType.logarithmic
        ? ViewportRange(
            Transforms.pow10(mapping.mappedXMin),
            Transforms.pow10(mapping.mappedXMin + mapping.mappedXRange),
          )
        : ViewportRange(lin.adjustedXMin, lin.adjustedXMax);
    final yRange = config.scale.yScale == ScaleType.logarithmic
        ? ViewportRange(
            Transforms.pow10(mapping.mappedYMin),
            Transforms.pow10(mapping.mappedYMin + mapping.mappedYRange),
          )
        : ViewportRange(lin.adjustedYMin, lin.adjustedYMax);

    return PlotRenderContext._(
      config: config,
      panZoom: panZoom,
      size: size,
      dataRect: lin.dataRect,
      xRange: xRange,
      yRange: yRange,
      xGridSpacing: lin.xGridSpacing,
      yGridSpacing: lin.yGridSpacing,
      adjustedXMin: mapping.mappedXMin,
      adjustedXRange: mapping.mappedXRange,
      dataWidth: lin.dataWidth,
      adjustedYMin: mapping.mappedYMin,
      adjustedYRange: mapping.mappedYRange,
      dataHeight: lin.dataHeight,
      padLeft: lin.padLeft,
      padTop: lin.padTop,
      canvasHeightMinusPadBottom: lin.canvasHeightMinusPadBottom,
      right: _PlotRenderContextMath.rightProjection(config, panZoom, mapping),
    );
  }

  /// Adjusts [minX], [maxX], [minY], [maxY] so the world-space
  /// aspect ratio matches the pixel-space aspect ratio (1:1
  /// unit-per-pixel on both axes) when `lockAspectRatio` is `true`
  /// and both scales are linear.
  ///
  /// This is the single source of truth for aspect-ratio adjustment;
  /// all call sites should delegate here instead of re-deriving the
  /// math.
  @internal
  static ({double minX, double maxX, double minY, double maxY})
  adjustForAspectRatio(
    double minX,
    double maxX,
    double minY,
    double maxY,
    double pixelWidth,
    double pixelHeight,
    bool lockAspectRatio,
    ScaleType xScale,
    ScaleType yScale,
  ) {
    if (!lockAspectRatio ||
        xScale != ScaleType.linear ||
        yScale != ScaleType.linear) {
      return (minX: minX, maxX: maxX, minY: minY, maxY: maxY);
    }
    if (pixelWidth <= 0 || pixelHeight <= 0) {
      return (minX: minX, maxX: maxX, minY: minY, maxY: maxY);
    }
    final double xSpan = maxX - minX;
    final double ySpan = maxY - minY;
    final double unitsPerPixelX = xSpan / pixelWidth;
    final double unitsPerPixelY = ySpan / pixelHeight;
    if (unitsPerPixelX > unitsPerPixelY) {
      final double newYSpan = unitsPerPixelX * pixelHeight;
      final double yCenter = (minY + maxY) / 2;
      return (
        minX: minX,
        maxX: maxX,
        minY: yCenter - newYSpan / 2,
        maxY: yCenter + newYSpan / 2,
      );
    } else {
      final double newXSpan = unitsPerPixelY * pixelWidth;
      final double xCenter = (minX + maxX) / 2;
      return (
        minX: xCenter - newXSpan / 2,
        maxX: xCenter + newXSpan / 2,
        minY: minY,
        maxY: maxY,
      );
    }
  }

  /// Maps a world X value to its canvas X coordinate in logical pixels.
  ///
  /// Applies the configured X scale (linear or log) and returns the
  /// position inside [dataRect], offset by the left padding. Uses the
  /// precomputed affine fast path when projecting linearly on finite inputs.
  @override
  double mapX(double x) {
    if (_fastX && x.isFinite) return _xBase + _xScale * x;
    return _mapXSlow(this, x);
  }

  /// Maps a world Y value to its canvas Y coordinate in logical pixels.
  ///
  /// Applies the configured Y scale (linear or log); returns the
  /// canvas-space Y flipped so that positive world Y maps downward
  /// inside [dataRect]. Uses the precomputed affine fast path on finite
  /// linear inputs.
  @override
  double mapY(double y) {
    if (_fastY && y.isFinite) return _yBase + _yScale * y;
    return _mapYSlow(this, y);
  }

  /// Maps [y] to a canvas Y using the specified Y axis side.
  ///
  /// Routes to the right-axis projection when [yAxis] is
  /// [YAxisSide.right] and a right Y axis is configured; otherwise
  /// delegates to [mapY].
  @override
  double mapYForAxis(double y, YAxisSide yAxis) {
    if (yAxis == YAxisSide.right && config.rightYAxis != null) {
      return _mapYToCanvasForRightAxis(this, y);
    }
    return mapY(y);
  }

  /// The canvas position of the data point [world] on the vertical axis
  /// [yAxis].
  Offset worldToCanvas(Offset world, [YAxisSide yAxis = YAxisSide.left]) =>
      Offset(mapX(world.dx), mapYForAxis(world.dy, yAxis));

  /// The data point at the position [canvas], read off the vertical axis
  /// [yAxis].
  Offset canvasToWorld(Offset canvas, [YAxisSide yAxis = YAxisSide.left]) =>
      Offset(unmapX(canvas.dx), unmapYForAxis(canvas.dy, yAxis));

  /// The affine map taking canvas points projected by [from] to the same
  /// world points projected by this context: `x' = sx * x + tx`,
  /// `y' = sy * y + ty`.
  ///
  /// Returns `null` unless both contexts project linearly on both axes (log
  /// axes and degenerate ranges have no affine form).
  @internal
  ({double sx, double sy, double tx, double ty})? affineFrom(
    PlotRenderContext from,
  ) => _affineFrom(this, from);

  /// Inverse of [mapX]: converts a canvas X in pixels back to a world X value.
  ///
  /// Undoes the configured X scale (returns `pow10` on log axes).
  double unmapX(double canvasX) => _unmapX(this, canvasX);

  /// Inverse of [mapY]: converts a canvas Y in pixels back to a world Y value.
  ///
  /// Undoes the Y-flip and the configured Y scale (returns `pow10` on
  /// log axes).
  double unmapY(double canvasY) => _unmapY(this, canvasY);

  /// Inverse of [mapYForAxis]: converts a canvas Y to a world Y for the
  /// given axis side.
  double unmapYForAxis(double canvasY, YAxisSide yAxis) {
    if (yAxis == YAxisSide.right && config.rightYAxis != null) {
      return _mapCanvasToYForRightAxis(this, canvasY);
    }
    return unmapY(canvasY);
  }

  /// Visible world range of the vertical axis on [side].
  ///
  /// The right axis has its own bounds, so anything that clips, samples or
  /// labels a series by its visible height must use the range of the axis that
  /// the series is drawn on. Falls back to [yRange] when the plot has no right
  /// axis.
  ViewportRange yRangeFor(YAxisSide side) {
    if (side != YAxisSide.right || !_rightAxisUsable) return yRange;
    final max = _rightAdjustedMin + _rightAdjustedRange;
    return config.scale.yScale == ScaleType.logarithmic
        ? ViewportRange(
            Transforms.pow10(_rightAdjustedMin),
            Transforms.pow10(max),
          )
        : ViewportRange(_rightAdjustedMin, max);
  }

  /// Returns `true` if [x] falls within [xRange] (inclusive on both ends).
  bool isXInRange(double x) => x >= xRange.min && x <= xRange.max;

  /// Returns `true` if [y] falls within [yRange] (inclusive on both ends).
  bool isYInRange(double y) => y >= yRange.min && y <= yRange.max;

  @override
  bool operator ==(Object other) =>
      other is PlotRenderContext &&
      other.config == config &&
      other.panZoom == panZoom &&
      other.size == size;

  @override
  int get hashCode => Object.hash(config, panZoom, size);

  @override
  String toString() =>
      'PlotRenderContext(size: $size, xRange: $xRange, yRange: $yRange)';
}
