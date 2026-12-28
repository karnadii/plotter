// Placement of the axis titles next to the tick labels. Part of the
// `axes_renderer.dart` library.
part of 'axes_renderer.dart';

/// Top of the X axis title.
///
/// The title follows the tick labels: under them when the canvas has room
/// there, which includes the theme's bottom padding, and above the axis
/// otherwise.
double _xAxisTitleTop({
  required double axisY,
  required double canvasHeight,
  required double titleHeight,
  required double tickLabelHeight,
}) {
  final maxTop = math.max(0.0, canvasHeight - titleHeight);
  final hasTicks = tickLabelHeight > 0;
  final tickTop = axisY + PlotConstants.labelMargin;
  final ticksBelow = !hasTicks || tickTop + tickLabelHeight <= canvasHeight;
  if (ticksBelow) {
    final below = hasTicks
        ? tickTop + tickLabelHeight + _axisLabelGap
        : tickTop;
    if (below + titleHeight <= canvasHeight) return below;
    return (axisY - PlotConstants.labelMargin - titleHeight).clamp(0.0, maxTop);
  }
  // The labels are pulled over the axis by the same distance that
  // `LabelRenderer` uses; stack the title on top of them.
  final labelsTop = axisY - 2 * PlotConstants.tickSize - 1.5 * tickLabelHeight;
  return (labelsTop - _axisLabelGap - titleHeight).clamp(0.0, maxTop);
}

/// Center of the rotated left Y axis title.
double _yAxisTitleCenterX({
  required double axisX,
  required double canvasWidth,
  required double titleExtent,
  required double tickLabelWidth,
  required double tickLabelHeight,
}) {
  final half = titleExtent / 2;
  final maxCenter = math.max(half, canvasWidth - half);
  final hasTicks = tickLabelWidth > 0;
  final outside = hasTicks
      ? axisX - PlotConstants.labelMargin - tickLabelWidth
      : axisX - PlotConstants.labelMargin;
  if (outside < 0 && hasTicks) {
    // The labels sit to the right of the axis; the title goes past them.
    final labelsRight =
        axisX +
        2 * PlotConstants.tickSize +
        0.5 * tickLabelHeight +
        tickLabelWidth;
    return (labelsRight + _axisLabelGap + half).clamp(half, maxCenter);
  }
  final center = outside - (hasTicks ? _axisLabelGap : 0) - half;
  if (center >= half) return center;
  return (axisX + PlotConstants.labelMargin + half).clamp(half, maxCenter);
}

/// Center of the rotated right Y axis title.
double _rightAxisTitleCenterX({
  required double axisX,
  required double canvasWidth,
  required double titleExtent,
  required double tickLabelWidth,
}) {
  final half = titleExtent / 2;
  final hasTicks = tickLabelWidth > 0;
  final ticksOutside =
      hasTicks &&
      axisX + PlotConstants.labelMargin + tickLabelWidth <= canvasWidth;
  final outside =
      axisX +
      PlotConstants.labelMargin +
      (ticksOutside ? tickLabelWidth + _axisLabelGap : 0) +
      half;
  if ((ticksOutside || !hasTicks) && outside + half <= canvasWidth) {
    return outside;
  }
  final labels = hasTicks && !ticksOutside
      ? tickLabelWidth + PlotConstants.labelMargin + _axisLabelGap
      : _axisLabelGap;
  return math.max(half, axisX - PlotConstants.tickSize - labels - half);
}

/// [title] and where to paint it along its [axis], as close to [box] as it can be
/// without touching what is [taken].
///
/// A title that is too long for that only has to keep clear of what is
/// [covered], and ends with an ellipsis where the room does.
(TextPainter, Rect) _placeTitle(
  TextPainter title,
  Rect box, {
  required List<Rect> covered,
  required List<Rect> taken,
  required Rect within,
  required Axis axis,
}) {
  final free = _uncovered(box, taken, within: within, axis: axis);
  if (free != null) return (title, free);
  final isAcross = axis == Axis.horizontal;
  // The ends of the free stretches: the edges of the plot and of every area
  // beside the title.
  final beside = [
    for (final area in covered)
      if (isAcross
          ? area.top < box.bottom && area.bottom > box.top
          : area.left < box.right && area.right > box.left)
        isAcross ? (area.left, area.right) : (area.top, area.bottom),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  var start = isAcross ? within.left : within.top;
  final last = isAcross ? within.right : within.bottom;
  var (from, to) = (start, start);
  for (final (areaStart, areaEnd) in [...beside, (last, last)]) {
    if (areaStart - start > to - from) (from, to) = (start, areaStart);
    start = math.max(start, areaEnd);
  }
  const gap = 8.0;
  final room = to - from - 2 * gap;
  // An ellipsis alone says nothing.
  if (room < 4 * title.height) return (title, box);
  final short = TextPainter(
    text: title.text,
    textDirection: title.textDirection,
    maxLines: 1,
    ellipsis: '\u2026',
  )..layout(maxWidth: room);
  return (
    short,
    isAcross
        ? Rect.fromLTWH(
            to - gap - short.width,
            box.top,
            short.width,
            short.height,
          )
        : Rect.fromLTWH(box.left, from + gap, short.height, short.width),
  );
}

/// The [box] of a title, moved along its [axis] to the nearest place [within] the
/// plot that nothing covers, or null when there is none.
Rect? _uncovered(
  Rect box,
  List<Rect> covered, {
  required Rect within,
  required Axis axis,
}) {
  const gap = 8.0;
  bool isFree(Rect place) =>
      !covered.any((area) => area.inflate(gap / 2).overlaps(place));
  final isAcross = axis == Axis.horizontal;
  if (isFree(box) &&
      (isAcross ? box.right <= within.right : box.bottom <= within.bottom)) {
    return box;
  }
  Rect? best;
  var bestDistance = double.infinity;
  for (final area in covered) {
    for (final shift in [
      if (isAcross) ...[
        area.left - gap - box.right,
        area.right + gap - box.left,
      ] else ...[
        area.top - gap - box.bottom,
        area.bottom + gap - box.top,
      ],
    ]) {
      final place = isAcross
          ? box.translate(shift, 0)
          : box.translate(0, shift);
      final fits = isAcross
          ? place.left >= within.left && place.right <= within.right
          : place.top >= within.top && place.bottom <= within.bottom;
      if (fits && isFree(place) && shift.abs() < bestDistance) {
        best = place;
        bestDistance = shift.abs();
      }
    }
  }
  return best;
}

/// Size of the widest and the tallest tick label on [axis], or [Size.zero]
/// when the axis shows no labels.
Size _tickLabelExtent(PlotRenderContext ctx, PlotAxis axis) {
  final style = AxisTicks.styleOf(ctx, axis);
  if (style == null || !style.showTickLabels) return Size.zero;
  final textStyle = LabelRenderer.tickLabelStyle(ctx, style);
  var width = 0.0;
  var height = 0.0;
  final labels = AxisTicks.of(ctx, axis).labels;
  // Edge labels are the widest ones on a normal axis; sampling the rest keeps
  // a very dense axis cheap.
  final stride = math.max(1, labels.length ~/ 50);
  for (var i = 0; i < labels.length; i++) {
    if (i % stride != 0 && i != labels.length - 1) continue;
    final painter = LabelLayoutCache.instance.acquire(
      labels[i].label,
      textStyle,
    );
    width = math.max(width, painter.width);
    height = math.max(height, painter.height);
  }
  return Size(width, height);
}
