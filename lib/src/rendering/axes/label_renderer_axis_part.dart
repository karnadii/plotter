// Tick marks and tick labels of the three axes. Part of the
// `label_renderer.dart` library so the formatting helpers stay in scope.
part of 'label_renderer.dart';

const double _labelGap = 4.0;

/// Smallest distance in pixels between two minor tick marks.
const double _minMinorTickGap = 3.0;

/// Gap between a label that is pulled over the axis and the tick it must
/// clear. Scales with the font height so a larger label keeps a
/// proportionally larger separation.
double _stickyOffset(double textHeight) =>
    PlotConstants.tickSize + 0.5 * textHeight;

bool _isLinear(ScaleSpec scale) =>
    scale.xScale == ScaleType.linear && scale.yScale == ScaleType.linear;

/// Whether the two axes cross inside the plot area with labels on both, so one
/// shared "0" beside the crossing stands for both zeros.
bool _sharesOriginLabel(PlotRenderContext ctx) {
  final config = ctx.config;
  final rect = ctx.dataRect;
  final x = ctx.mapX(0);
  final y = ctx.mapY(0);
  return _isLinear(config.scale) &&
      config.xAxis.showTickLabels &&
      config.yAxis.showTickLabels &&
      x >= rect.left &&
      x <= rect.right &&
      y >= rect.top &&
      y <= rect.bottom;
}

void _drawLabelsImpl(Canvas canvas, PlotRenderContext ctx) {
  final config = ctx.config;
  for (final axis in PlotAxis.values) {
    if (AxisTicks.styleOf(ctx, axis)?.showTickLabels ?? false) {
      _drawTickMarks(canvas, ctx, axis);
    }
  }
  for (final label in _placeLabels(ctx)) {
    paintTextWithHalo(
      canvas,
      label.painter,
      label.offset,
      config.theme.backgroundColor,
    );
  }
}

List<PlacedTickLabel> _placeLabels(PlotRenderContext ctx) {
  final config = ctx.config;
  final sharedOrigin = _sharesOriginLabel(ctx);
  final horizontal = [
    if (config.xAxis.showTickLabels)
      ..._placeXLabels(ctx, skipZero: sharedOrigin),
    if (sharedOrigin) _placeOriginLabel(ctx),
  ];
  final vertical = [
    if (config.yAxis.showTickLabels)
      ..._placeVerticalLabels(ctx, PlotAxis.left, skipZero: sharedOrigin),
    if (config.rightYAxis?.style.showTickLabels ?? false)
      ..._placeVerticalLabels(ctx, PlotAxis.right, skipZero: false),
  ];
  return [
    ...horizontal,
    // Where the axes meet in a corner, two labels can want the same spot.
    for (final label in vertical)
      if (!horizontal.any((other) => other.bounds.overlaps(label.bounds)))
        label,
  ];
}

Paint _tickPaint(PlotRenderContext ctx, AxisStyle style) => Paint()
  ..color = style.color ?? ctx.config.theme.axisColor
  ..strokeWidth = PlotConstants.defaultTickLineWidth;

/// Minor subdivisions per major step, matching the minor grid lines.
int _minorSubdivisions(PlotGrid grid, double spacing) =>
    switch (grid) {
      CartesianGrid(:final minorSubdivisions) => minorSubdivisions,
      PolarGrid(:final minorSubdivisions) => minorSubdivisions,
      IsometricGrid(:final minorSubdivisions) => minorSubdivisions,
      _ => null,
    } ??
    GridSpacingCalculator.calculateMinorSubdivisions(spacing);

/// World values of the minor tick marks of [axis].
Iterable<double> _minorTicks(
  PlotRenderContext ctx,
  PlotAxis axis,
  AxisTicks ticks,
) sync* {
  final style = AxisTicks.styleOf(ctx, axis);
  final spacing = ticks.spacing;
  if (style == null || !style.showMinorTicks) return;
  final range = AxisTicks.visibleRange(ctx, axis);
  final length = axis == PlotAxis.x ? ctx.dataRect.width : ctx.dataRect.height;
  if (spacing != null) {
    final sub = _minorSubdivisions(ctx.config.grid, spacing);
    if (sub <= 1) return;
    final minor = spacing / sub;
    if (length * minor / range.range < _minMinorTickGap) return;
    final first = (range.min / minor).ceil();
    final last = (range.max / minor).floor();
    for (var i = first; i <= last; i++) {
      if (i % sub != 0) yield i * minor;
    }
    return;
  }
  final scale = axis == PlotAxis.x
      ? ctx.config.scale.xScale
      : ctx.config.scale.yScale;
  if (scale != ScaleType.logarithmic || range.min <= 0) return;
  final lo = math.log(range.min) / math.ln10;
  final hi = math.log(range.max) / math.ln10;
  // The tightest pair in a decade is 9 to 10, 0.046 decades apart.
  if (length / (hi - lo) * 0.0457 < _minMinorTickGap) return;
  for (var decade = lo.floor(); decade <= hi.floor(); decade++) {
    for (var m = 2; m <= 9; m++) {
      final value = m * math.pow(10.0, decade).toDouble();
      if (value >= range.min && value <= range.max) yield value;
    }
  }
}

/// Labels that fit side by side when each one needs [extent] pixels.
///
/// Evenly spaced ticks are thinned by their distance from zero, so panning
/// does not change which values are labelled. Everything else is thinned by
/// the overlap test of the caller.
Iterable<(AxisTick, TextPainter)> _fittingLabels(
  PlotRenderContext ctx,
  List<AxisTick> ticks,
  TextStyle style,
  double Function(double value) position,
  double Function(TextPainter label) extent,
) {
  final painters = [
    for (final tick in ticks)
      (tick, LabelLayoutCache.instance.acquire(tick.label, style)),
  ];
  if (ticks.length < 2 || ticks.first.index == null) return painters;
  var widest = 0.0;
  for (final (_, painter) in painters) {
    widest = math.max(widest, extent(painter));
  }
  final pitch =
      (position(ticks.last.value) - position(ticks.first.value)).abs() /
      (ticks.last.index! - ticks.first.index!);
  final stride = AxisTicks.strideFor(pitch, widest + _labelGap);
  return painters.where((entry) => entry.$1.index! % stride == 0);
}

/// Canvas position of the line that the tick marks of [axis] sit on.
///
/// An axis follows zero while zero is in view and otherwise stays at the
/// nearest edge of the plot area, like its spine.
double _axisPosition(PlotRenderContext ctx, PlotAxis axis) {
  final rect = ctx.dataRect;
  return switch (axis) {
    PlotAxis.x => ctx.mapY(0).clamp(rect.top, rect.bottom).toDouble(),
    PlotAxis.left => ctx.mapX(0).clamp(rect.left, rect.right).toDouble(),
    PlotAxis.right => rect.right,
  };
}

/// Maps a value of [axis] to its position along that axis.
double Function(double value) _positionOn(
  PlotRenderContext ctx,
  PlotAxis axis,
) => switch (axis) {
  PlotAxis.x => ctx.mapX,
  PlotAxis.left => ctx.mapY,
  PlotAxis.right => (value) => ctx.mapYForAxis(value, YAxisSide.right),
};

void _drawTickMarks(Canvas canvas, PlotRenderContext ctx, PlotAxis axis) {
  final style = AxisTicks.styleOf(ctx, axis)!;
  final ticks = AxisTicks.of(ctx, axis);
  final position = _positionOn(ctx, axis);
  final line = _axisPosition(ctx, axis);
  final positiveOnly = style.spineExtent == AxisSpineExtent.positive;
  final paint = _tickPaint(ctx, style);
  void mark(double value, double size) {
    if (positiveOnly && value < 0) return;
    final at = position(value);
    if (axis == PlotAxis.x) {
      canvas.drawLine(Offset(at, line - size), Offset(at, line + size), paint);
      return;
    }
    // Marks of the right axis point into the plot area only.
    final end = axis == PlotAxis.right ? line : line + size;
    canvas.drawLine(Offset(line - size, at), Offset(end, at), paint);
  }

  for (final value in ticks.major) {
    mark(value, PlotConstants.tickSize);
  }
  for (final value in _minorTicks(ctx, axis, ticks)) {
    mark(value, PlotConstants.tickSize / 2);
  }
}

PlacedTickLabel _placeOriginLabel(PlotRenderContext ctx) {
  final painter = LabelLayoutCache.instance.acquire(
    ctx.config.localizations.localizeNumber('0'),
    LabelRenderer.tickLabelStyle(ctx, ctx.config.xAxis),
  );
  final maxX = math.max(0.0, ctx.size.width - painter.width);
  final maxY = math.max(0.0, ctx.size.height - painter.height);
  return PlacedTickLabel(
    PlotAxis.x,
    0,
    painter,
    Offset(
      (ctx.mapX(0) - painter.width - 4).clamp(0.0, maxX),
      (ctx.mapY(0) + 4).clamp(0.0, maxY),
    ),
  );
}

List<PlacedTickLabel> _placeXLabels(
  PlotRenderContext ctx, {
  required bool skipZero,
}) {
  final config = ctx.config;
  final style = config.xAxis;
  final isPolar = config.grid is PolarGrid && _isLinear(config.scale);
  final positiveOnly = style.spineExtent == AxisSpineExtent.positive;
  final axisY = _axisPosition(ctx, PlotAxis.x);
  final placed = <PlacedTickLabel>[];
  for (final (tick, painter) in _fittingLabels(
    ctx,
    AxisTicks.of(ctx, PlotAxis.x).labels,
    LabelRenderer.tickLabelStyle(ctx, style),
    ctx.mapX,
    (label) => label.width,
  )) {
    if (skipZero && tick.value == 0) continue;
    if (positiveOnly && tick.value < 0) continue;
    // The polar rings label the positive half of this axis themselves.
    if (isPolar && tick.value > 0) continue;
    if (painter.width > ctx.size.width) continue;

    // A label at the edge moves inward instead of being cut in half.
    final left = (ctx.mapX(tick.value) - painter.width / 2).clamp(
      0.0,
      ctx.size.width - painter.width,
    );
    if (placed.isNotEmpty && left < placed.last.bounds.right + _labelGap) {
      continue;
    }

    // Below the axis when there is room, which includes the theme's bottom
    // padding, and otherwise above it.
    var top = axisY + PlotConstants.labelMargin;
    if (top + painter.height > ctx.size.height) {
      top =
          axisY -
          PlotConstants.tickSize -
          _stickyOffset(painter.height) -
          painter.height;
    }
    if (top < 0) top = 0;
    if (top + painter.height > ctx.size.height) continue;
    placed.add(
      PlacedTickLabel(PlotAxis.x, tick.value, painter, Offset(left, top)),
    );
  }
  return placed;
}

List<PlacedTickLabel> _placeVerticalLabels(
  PlotRenderContext ctx,
  PlotAxis axis, {
  required bool skipZero,
}) {
  final style = AxisTicks.styleOf(ctx, axis)!;
  final position = _positionOn(ctx, axis);
  final axisX = _axisPosition(ctx, axis);
  final positiveOnly = style.spineExtent == AxisSpineExtent.positive;
  final placed = <PlacedTickLabel>[];
  for (final (tick, painter) in _fittingLabels(
    ctx,
    AxisTicks.of(ctx, axis).labels,
    LabelRenderer.tickLabelStyle(ctx, style),
    position,
    (label) => label.height,
  )) {
    if (skipZero && tick.value == 0) continue;
    if (positiveOnly && tick.value < 0) continue;
    if (painter.height > ctx.size.height) continue;
    final top = (position(tick.value) - painter.height / 2).clamp(
      0.0,
      ctx.size.height - painter.height,
    );
    // Values ascend, so labels run from the bottom of the plot to the top.
    if (placed.isNotEmpty &&
        top + painter.height > placed.last.bounds.top - _labelGap) {
      continue;
    }
    final left = axis == PlotAxis.right
        ? _rightLabelLeft(ctx, axisX, painter)
        : _leftLabelLeft(ctx, axisX, painter);
    if (left < 0 || left + painter.width > ctx.size.width) continue;
    placed.add(PlacedTickLabel(axis, tick.value, painter, Offset(left, top)));
  }
  return placed;
}

/// Left edge of a label on the left Y axis: outside the axis when the canvas
/// has room there, which includes the theme's padding, and otherwise inside.
double _leftLabelLeft(
  PlotRenderContext ctx,
  double axisX,
  TextPainter painter,
) {
  final outside = axisX - painter.width - PlotConstants.labelMargin;
  if (outside >= 0) return outside;
  final inside = axisX + PlotConstants.tickSize + _stickyOffset(painter.height);
  return math.min(inside, ctx.size.width - painter.width);
}

/// Left edge of a label on the right Y axis, by the same rule mirrored.
double _rightLabelLeft(
  PlotRenderContext ctx,
  double axisX,
  TextPainter painter,
) {
  final outside = axisX + PlotConstants.labelMargin;
  if (outside + painter.width <= ctx.size.width) return outside;
  return axisX -
      PlotConstants.tickSize -
      PlotConstants.labelMargin -
      painter.width;
}
