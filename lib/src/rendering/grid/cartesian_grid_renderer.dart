// Cartesian, dots and isometric grid painting. Part of the
// `grid_renderer.dart` library so shared helpers stay in scope.
part of 'grid_renderer.dart';

Color _resolvedMajorColor(Color? c) => c ?? _fallbackGridColor;

/// Applies the configured opacity layers to a grid color.
Color _engineColor(
  PlotRenderContext ctx,
  Color base, {
  required _GridLayerKind layer,
}) {
  final engine = ctx.config.chromeConfig;
  final alpha = switch (layer) {
    _GridLayerKind.major => engine.opacity.major,
    _GridLayerKind.minor => engine.opacity.minor,
    _GridLayerKind.subMinor => engine.opacity.subMinor,
  };
  return base.withValues(alpha: (base.a * alpha).clamp(0.0, 1.0));
}

Color _minorWithEngine(
  PlotRenderContext ctx,
  Color? majorColor,
  Color? minorColor,
) {
  final base = _resolvedMajorColor(majorColor);
  final opacity = ctx.config.chromeConfig.opacity;
  if (opacity == OpacityLayers.opaque) {
    return minorColor ?? base.withValues(alpha: base.a * 0.4);
  }
  if (minorColor != null) {
    return _engineColor(ctx, minorColor, layer: _GridLayerKind.minor);
  }
  return base.withValues(
    alpha: (base.a * opacity.minor * 0.55).clamp(0.0, 1.0),
  );
}

Color _subMinorWithEngine(
  PlotRenderContext ctx,
  Color? majorColor,
  Color? subMinorColor,
) {
  final base = _resolvedMajorColor(majorColor);
  final opacity = ctx.config.chromeConfig.opacity;
  if (opacity == OpacityLayers.opaque) {
    return subMinorColor ?? base.withValues(alpha: base.a * 0.15);
  }
  if (subMinorColor != null) {
    return _engineColor(ctx, subMinorColor, layer: _GridLayerKind.subMinor);
  }
  return base.withValues(
    alpha: (base.a * opacity.subMinor * 0.35).clamp(0.0, 1.0),
  );
}

/// Center for a [strokeWidth] line at [v] that keeps its edges on pixels.
///
/// A line one pixel wide is crisp when its center sits between two whole
/// pixels, at every whole device pixel ratio. A line two pixels wide is crisp
/// on the whole pixel. The result stays inside `[min, max]`, so a line at the
/// edge of the plot area is not cut in half.
double _snapLine(double v, double strokeWidth, double min, double max) {
  final even = strokeWidth >= 1.5 && strokeWidth.round().isEven;
  final snapped = even ? v.roundToDouble() : v.floorToDouble() + 0.5;
  final half = strokeWidth / 2;
  if (max - min < strokeWidth) return (min + max) / 2;
  return snapped.clamp(min + half, max - half).toDouble();
}

/// Appends a line across the plot area at every X in [values].
void _addVerticals(
  List<LineSegment> out,
  PlotRenderContext ctx,
  Iterable<double> values,
  double strokeWidth,
) {
  final rect = ctx.dataRect;
  for (final value in values) {
    final x = ctx.mapX(value);
    if (x < rect.left - 0.5 || x > rect.right + 0.5) continue;
    final snapped = _snapLine(x, strokeWidth, rect.left, rect.right);
    out.add((
      start: Offset(snapped, rect.top),
      end: Offset(snapped, rect.bottom),
    ));
  }
}

/// Appends a line across the plot area at every Y in [values].
void _addHorizontals(
  List<LineSegment> out,
  PlotRenderContext ctx,
  Iterable<double> values,
  double strokeWidth,
) {
  final rect = ctx.dataRect;
  for (final value in values) {
    final y = ctx.mapY(value);
    if (y < rect.top - 0.5 || y > rect.bottom + 0.5) continue;
    final snapped = _snapLine(y, strokeWidth, rect.top, rect.bottom);
    out.add((
      start: Offset(rect.left, snapped),
      end: Offset(rect.right, snapped),
    ));
  }
}

/// Multiples of [spacing] inside [range], without those that are also
/// multiples of `spacing * skipEvery`.
///
/// Yields nothing when the lines would be closer than [_minPixelGap]: a
/// partly drawn or solid block of minor lines carries no information.
Iterable<double> _subdivisions(
  ViewportRange range,
  double spacing,
  int skipEvery,
  double pixelLength,
) sync* {
  if (!isUsableSpacing(spacing) || skipEvery < 2) return;
  if (!range.range.isFinite || range.range <= 0) return;
  if (pixelLength * spacing / range.range < _minPixelGap) return;
  final first = range.min / spacing;
  final last = range.max / spacing;
  if (!first.isFinite || !last.isFinite) return;
  for (var i = first.ceil(); i <= last.floor(); i++) {
    if (i % skipEvery != 0) yield i * spacing;
  }
}

Paint _strokePaint(String key, Color color, double width) =>
    PaintCache.instance.get(key, Paint.new)
      ..color = color
      ..strokeWidth = width
      ..style = PaintingStyle.stroke;

// ── Cartesian ──────────────────────────────────────────────────────────────

/// Paints a cartesian grid on linear, calendar and logarithmic axes.
///
/// Major lines come from [AxisTicks], so every one of them has a tick mark.
/// Each axis resolves its own minor lines, so a plot with one logarithmic axis
/// still gets even minor lines on the other.
void _drawCartesianGrid(
  Canvas canvas,
  PlotRenderContext ctx,
  CartesianGrid grid,
) {
  final xTicks = AxisTicks.of(ctx, PlotAxis.x);
  final yTicks = AxisTicks.of(ctx, PlotAxis.left);
  final scale = ctx.config.scale;
  final dashPattern = grid.lineStyle.dashPattern;
  final dashAnchor = Offset(
    ctx.mapX(scale.xScale == ScaleType.logarithmic ? 1 : 0),
    ctx.mapY(scale.yScale == ScaleType.logarithmic ? 1 : 0),
  );
  void stroke(List<LineSegment> segments, Paint paint) {
    if (segments.isEmpty) return;
    canvas.drawPath(
      lineStylePath(segments, dashPattern, anchor: dashAnchor),
      paint,
    );
  }

  if (grid.showMinor) {
    final minor = <LineSegment>[];
    final subMinor = <LineSegment>[];
    void collect(
      PlotAxis axis,
      AxisTicks ticks,
      void Function(List<LineSegment>, Iterable<double>, double) add,
    ) {
      final lines = _minorLines(ctx, axis, ticks, grid);
      add(minor, lines.minor, grid.minorLineWidth);
      if (grid.showSubMinor) {
        add(subMinor, lines.subMinor, grid.subMinorLineWidth);
      }
    }

    collect(PlotAxis.x, xTicks, (out, v, w) => _addVerticals(out, ctx, v, w));
    collect(
      PlotAxis.left,
      yTicks,
      (out, v, w) => _addHorizontals(out, ctx, v, w),
    );
    stroke(
      subMinor,
      _strokePaint(
        'grid.subMinor',
        _subMinorWithEngine(ctx, grid.color, grid.subMinorColor),
        grid.subMinorLineWidth,
      ),
    );
    stroke(
      minor,
      _strokePaint(
        'grid.minor',
        _minorWithEngine(ctx, grid.color, grid.minorColor),
        grid.minorLineWidth,
      ),
    );
  }

  final major = <LineSegment>[];
  _addVerticals(major, ctx, xTicks.major, grid.lineWidth);
  _addHorizontals(major, ctx, yTicks.major, grid.lineWidth);
  stroke(
    major,
    _strokePaint(
      'grid.major',
      _engineColor(
        ctx,
        _resolvedMajorColor(grid.color),
        layer: _GridLayerKind.major,
      ),
      grid.lineWidth,
    ),
  );
}

/// Minor and sub-minor grid values of [axis].
({Iterable<double> minor, Iterable<double> subMinor}) _minorLines(
  PlotRenderContext ctx,
  PlotAxis axis,
  AxisTicks ticks,
  CartesianGrid grid,
) {
  final isX = axis == PlotAxis.x;
  final range = isX ? ctx.xRange : ctx.yRange;
  final length = isX ? ctx.dataRect.width : ctx.dataRect.height;
  final scale = ctx.config.scale;
  if ((isX ? scale.xScale : scale.yScale) == ScaleType.logarithmic) {
    return (minor: _decadeLines(range, length), subMinor: const []);
  }
  final spacing = ticks.spacing;
  // Calendar ticks have no even subdivision that means anything.
  if (spacing == null) return (minor: const [], subMinor: const []);
  final divisions =
      grid.minorSubdivisions ??
      GridSpacingCalculator.calculateMinorSubdivisions(spacing);
  if (divisions < 2) return (minor: const [], subMinor: const []);
  final minorSpacing = spacing / divisions;
  return (
    minor: _subdivisions(range, minorSpacing, divisions, length),
    subMinor: _subdivisions(range, minorSpacing / divisions, divisions, length),
  );
}
