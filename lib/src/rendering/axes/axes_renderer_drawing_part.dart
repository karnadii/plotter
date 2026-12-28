// Axis spines, arrowheads and titles. Part of the `axes_renderer.dart`
// library.
part of 'axes_renderer.dart';

const double _axisLabelGap = 4.0;

/// Strokes the X / Y axis spines, optional right Y axis, and
/// their endpoint arrowheads. Skips spines that fall entirely
/// outside the data rect.
void _drawAxesLinesImpl(Canvas canvas, PlotRenderContext ctx) {
  final config = ctx.config;
  final size = ctx.size;
  final defaultColor = config.theme.axisColor;
  final xAxisColor = config.xAxis.color ?? defaultColor;
  final yAxisColor = config.yAxis.color ?? defaultColor;

  final dataLeft = ctx.dataRect.left;
  final dataRight = ctx.dataRect.right;
  final dataTop = ctx.dataRect.top;
  final dataBottom = ctx.dataRect.bottom;

  final double xAxisY = ctx.mapY(0);
  final double yAxisX = ctx.mapX(0);

  // Smart pinning: each spine follows its origin coordinate while it is
  // visible; when the viewport excludes 0 the spine pins to the nearest
  // data-rect edge instead of vanishing. Ticks, tick labels, and axis
  // titles already anchor at these clamped positions — a spine-less edge
  // of floating numbers (the polar/log/panned symptom) is inconsistent,
  // and the pinned side flips deterministically with the viewport.
  final double xSpineY = xAxisY.clamp(dataTop, dataBottom).toDouble();
  final double ySpineX = yAxisX.clamp(dataLeft, dataRight).toDouble();

  if (config.xAxis.showSpine) {
    final xStart = config.xAxis.spineExtent == AxisSpineExtent.positive
        ? ySpineX
        : dataLeft;
    if (xStart < dataRight) {
      _drawSpine(
        canvas,
        Offset(xStart, xSpineY),
        Offset(dataRight, xSpineY),
        xAxisColor,
        config.xAxis.lineStyle,
      );

      _drawAxisArrows(
        canvas,
        size,
        _effectiveArrows(config.xAxis.arrows, config.xAxis.spineExtent),
        xAxisColor,
        Offset(xStart, xSpineY),
        Offset(dataRight, xSpineY),
        isHorizontal: true,
        arrowHead: config.xAxis.arrowHead,
      );
    }
  }

  if (config.yAxis.showSpine) {
    final yStart = config.yAxis.spineExtent == AxisSpineExtent.positive
        ? xSpineY
        : dataBottom;
    if (yStart > dataTop) {
      _drawSpine(
        canvas,
        Offset(ySpineX, dataTop),
        Offset(ySpineX, yStart),
        yAxisColor,
        config.yAxis.lineStyle,
      );

      _drawAxisArrows(
        canvas,
        size,
        _effectiveArrows(config.yAxis.arrows, config.yAxis.spineExtent),
        yAxisColor,
        Offset(ySpineX, yStart),
        Offset(ySpineX, dataTop),
        isHorizontal: false,
        arrowHead: config.yAxis.arrowHead,
      );
    }
  }

  final rya = config.rightYAxis;
  if (rya != null && rya.style.showSpine) {
    _drawSpine(
      canvas,
      Offset(dataRight, dataTop),
      Offset(dataRight, dataBottom),
      rya.style.color ?? defaultColor,
      rya.style.lineStyle,
    );
  }
}

/// Strokes a single axis spine from [from] to [to] using the
/// configured [PlotLineStyle]. Solid passes through `canvas.drawLine`
/// (zero allocations, no dash loop); non-solid builds a `Path` and
/// hands it to `dashPath()` so the same dash pattern works as for
/// the grid.
void _drawSpine(
  Canvas canvas,
  Offset from,
  Offset to,
  Color color,
  PlotLineStyle style,
) {
  // `style = PaintingStyle.stroke` is required for the non-solid
  // branch — Paint's default is fill, which would render an empty
  // 1-segment path interior as nothing. drawLine strokes regardless,
  // so it's a no-op there.
  final paint = PaintCache.instance.get('axes.spine', Paint.new)
    ..color = color
    ..strokeWidth = PlotConstants.defaultAxisLineWidth
    ..style = PaintingStyle.stroke;

  final pattern = style.dashPattern;
  if (pattern == null) {
    canvas.drawLine(from, to, paint);
    return;
  }
  final path = Path()
    ..moveTo(from.dx, from.dy)
    ..lineTo(to.dx, to.dy);
  canvas.drawPath(dashPath(path, pattern), paint);
}

/// Paints the axis titles (`AxisStyle.title`) of the X axis, the left Y axis
/// and the optional right Y axis. Tick labels are drawn by [LabelRenderer].
void _drawAxisTitlesImpl(
  Canvas canvas,
  PlotRenderContext ctx,
  List<Rect> covered,
) {
  final config = ctx.config;
  final rect = ctx.dataRect;

  // The titles stay out of each other's way too.
  final taken = [...covered];

  final yTitle = config.yAxis.title;
  if (yTitle != null && yTitle.isNotEmpty) {
    final painter = _titlePainter(ctx, yTitle, config.yAxis);
    final ticks = _tickLabelExtent(ctx, PlotAxis.left);
    taken.add(
      _paintVerticalTitle(
        canvas,
        ctx,
        painter,
        Offset(
          _yAxisTitleCenterX(
            axisX: ctx.mapX(0).clamp(rect.left, rect.right).toDouble(),
            canvasWidth: ctx.size.width,
            titleExtent: painter.height,
            tickLabelWidth: ticks.width,
            tickLabelHeight: ticks.height,
          ),
          rect.top + painter.width / 2 + 8,
        ),
        covered,
        taken,
      ),
    );
  }

  final right = config.rightYAxis?.style;
  final rightTitle = right?.title;
  if (right != null && rightTitle != null && rightTitle.isNotEmpty) {
    final painter = _titlePainter(ctx, rightTitle, right);
    taken.add(
      _paintVerticalTitle(
        canvas,
        ctx,
        painter,
        Offset(
          _rightAxisTitleCenterX(
            axisX: rect.right,
            canvasWidth: ctx.size.width,
            titleExtent: painter.height,
            tickLabelWidth: _tickLabelExtent(ctx, PlotAxis.right).width,
          ),
          rect.center.dy,
        ),
        covered,
        taken,
      ),
    );
  }

  final xTitle = config.xAxis.title;
  if (xTitle != null && xTitle.isNotEmpty) {
    final whole = _titlePainter(ctx, xTitle, config.xAxis);
    final (painter, place) = _placeTitle(
      whole,
      Offset(
            math.max(rect.left, rect.right - whole.width - 16),
            _xAxisTitleTop(
              axisY: ctx.mapY(0).clamp(rect.top, rect.bottom).toDouble(),
              canvasHeight: ctx.size.height,
              titleHeight: whole.height,
              tickLabelHeight: _tickLabelExtent(ctx, PlotAxis.x).height,
            ),
          ) &
          whole.size,
      covered: covered,
      taken: taken,
      within: rect,
      axis: Axis.horizontal,
    );
    paintTextWithHalo(
      canvas,
      painter,
      place.topLeft,
      config.theme.backgroundColor,
    );
  }
}

TextPainter _titlePainter(
  PlotRenderContext ctx,
  String title,
  AxisStyle style,
) {
  return LabelLayoutCache.instance.acquire(
    title,
    ctx.config.textStyle(
      style: style.titleStyle,
      color: style.color,
      fontSize: PlotConstants.responsiveFontSize(
        ctx.dataRect,
        PlotConstants.labelFontSize,
      ),
      fontWeight: FontWeight.w600,
    ),
  );
}

/// Paints a title that reads from the bottom to the top, around [center] if
/// there is room, and returns its place.
Rect _paintVerticalTitle(
  Canvas canvas,
  PlotRenderContext ctx,
  TextPainter whole,
  Offset center,
  List<Rect> covered,
  List<Rect> taken,
) {
  final (painter, place) = _placeTitle(
    whole,
    Rect.fromCenter(center: center, width: whole.height, height: whole.width),
    covered: covered,
    taken: taken,
    within: ctx.dataRect,
    axis: Axis.vertical,
  );
  canvas.save();
  canvas.translate(place.center.dx, place.center.dy);
  canvas.rotate(-math.pi / 2);
  paintTextWithHalo(
    canvas,
    painter,
    Offset(-painter.width / 2, -painter.height / 2),
    ctx.config.theme.backgroundColor,
  );
  canvas.restore();
  return place;
}

/// Maps the configured arrow direction through the active [AxisSpineExtent].
/// In `AxisSpineExtent.positive` mode the spine only spans the positive side,
/// so a negative-end arrowhead would float into empty space — drop it
/// by collapsing `both` to `positive`.
ArrowDirection _effectiveArrows(
  ArrowDirection arrows,
  AxisSpineExtent spineExtent,
) {
  if (spineExtent == AxisSpineExtent.positive &&
      arrows == ArrowDirection.both) {
    return ArrowDirection.positive;
  }
  return arrows;
}

void _drawAxisArrows(
  Canvas canvas,
  Size size,
  ArrowDirection direction,
  Color color,
  Offset negativeEnd,
  Offset positiveEnd, {
  required bool isHorizontal,
  required ArrowHeadStyle arrowHead,
}) {
  switch (direction) {
    case ArrowDirection.none:
      return;
    case ArrowDirection.positive:
      _drawArrowhead(
        canvas,
        positiveEnd,
        color,
        isHorizontal,
        arrowHead: arrowHead,
        isPositive: true,
      );
    case ArrowDirection.both:
      _drawArrowhead(
        canvas,
        positiveEnd,
        color,
        isHorizontal,
        arrowHead: arrowHead,
        isPositive: true,
      );
      _drawArrowhead(
        canvas,
        negativeEnd,
        color,
        isHorizontal,
        arrowHead: arrowHead,
        isPositive: false,
      );
  }
}

void _drawArrowhead(
  Canvas canvas,
  Offset tip,
  Color color,
  bool isHorizontal, {
  required bool isPositive,
  required ArrowHeadStyle arrowHead,
}) {
  const length = PlotConstants.arrowLength;
  const width = PlotConstants.arrowWidth;

  if (arrowHead == ArrowHeadStyle.chevron) {
    // Open ">" — two strokes meeting at the tip. Stroke width
    // matches the spine (defaultAxisLineWidth) so the chevron
    // visually pairs with the axis line. The wing endpoints use the
    // full `width` (not width/2 as the triangle base does) so the
    // apex angle opens to ~100° instead of the ~33° the triangle
    // proportions would give — at the triangle's aspect ratio the
    // chevron looked like a filled wedge, not a chevron.
    final paint = PaintCache.instance.get('axes.arrow.stroke', Paint.new)
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = PlotConstants.defaultAxisLineWidth
      ..strokeJoin = StrokeJoin.round;
    if (isHorizontal) {
      final wingX = tip.dx + (isPositive ? -length : length);
      canvas.drawLine(Offset(wingX, tip.dy - width), tip, paint);
      canvas.drawLine(Offset(wingX, tip.dy + width), tip, paint);
    } else {
      final wingY = tip.dy + (isPositive ? -length : length);
      canvas.drawLine(Offset(tip.dx - width, wingY), tip, paint);
      canvas.drawLine(Offset(tip.dx + width, wingY), tip, paint);
    }
    return;
  }

  // Filled triangle (default).
  final paint = PaintCache.instance.get('axes.arrow.fill', Paint.new)
    ..color = color
    ..style = PaintingStyle.fill;

  final path = Path();
  path.moveTo(tip.dx, tip.dy);

  if (isHorizontal) {
    final sign = isPositive ? -1.0 : 1.0;
    path.lineTo(tip.dx + sign * length, tip.dy - width / 2);
    path.lineTo(tip.dx + sign * length, tip.dy + width / 2);
  } else {
    final sign = isPositive ? 1.0 : -1.0;
    path.lineTo(tip.dx - width / 2, tip.dy + sign * length);
    path.lineTo(tip.dx + width / 2, tip.dy + sign * length);
  }

  path.close();
  canvas.drawPath(path, paint);
}
