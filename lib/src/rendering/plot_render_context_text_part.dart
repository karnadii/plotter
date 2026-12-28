part of 'plot_render_context.dart';

/// [value] on one axis as the reader sees it.
///
/// [spacing] is the distance between two grid lines on an evenly spaced axis.
String _textOn(
  ResolvedConfig config,
  double value, {
  required AxisType type,
  required ViewportRange range,
  required double? spacing,
}) {
  final words = config.localizations;
  if (type == AxisType.dateTime) {
    if (!value.isFinite || value.abs() > DateTickStep.maxEpochMilliseconds) {
      return '';
    }
    return words.fullDate(
      DateTime.fromMillisecondsSinceEpoch(value.round()),
      _dateUnitFor(range.range),
    );
  }
  // Close to the curve the usual two decimals say the same number everywhere.
  final isClose = spacing != null && spacing < 1 && isUsableSpacing(spacing);
  return words.localizeNumber(
    PlotNumberFormatter.format(value, gridSpacing: isClose ? spacing : null),
  );
}

/// How exact a date has to be on an axis that shows [range] milliseconds.
DateTickUnit _dateUnitFor(double range) {
  if (range > 3 * DateTickUnit.day.milliseconds) return DateTickUnit.day;
  if (range > 10 * DateTickUnit.minute.milliseconds) return DateTickUnit.minute;
  if (range > 10 * DateTickUnit.second.milliseconds) return DateTickUnit.second;
  return DateTickUnit.millisecond;
}
