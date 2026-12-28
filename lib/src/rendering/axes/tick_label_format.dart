/// Text of the tick labels.
library;

import '../../core/date_ticks.dart';
import '../../core/enums.dart';
import '../../core/plot_number_formatter.dart';
import '../../l10n/plot_localizations.dart';

/// Text of a tick at [value], in milliseconds, when ticks are some [unit]s
/// apart.
///
/// A tick at local midnight shows the date, so a plot of a few hours still
/// tells the reader which day it is.
String formatDateTick(
  double value,
  DateTickUnit unit, [
  PlotLocalizations words = const PlotLocalizations(),
]) {
  // Views beyond the dates that DateTime can represent have no labels.
  if (!value.isFinite || value.abs() > DateTickStep.maxEpochMilliseconds) {
    return '';
  }
  final d = DateTime.fromMillisecondsSinceEpoch(value.round());
  final isMidnight =
      d.hour == 0 && d.minute == 0 && d.second == 0 && d.millisecond == 0;
  final isTimeOfDay = unit == DateTickUnit.hour || unit == DateTickUnit.minute;
  return words.dateTick(d, isTimeOfDay && isMidnight ? DateTickUnit.day : unit);
}

/// Text of a tick at [value] when ticks are [gridSpacing] apart.
///
/// [largest] is the largest magnitude on the axis, so that all its labels use
/// one notation.
String formatTickValue(
  double value,
  double gridSpacing,
  AxisType axisType, {
  bool usePiLabels = false,
  double? largest,
  PlotLocalizations words = const PlotLocalizations(),
}) {
  if (axisType == AxisType.dateTime) {
    // The spacing isn't a calendar step here, so the largest unit that fits in
    // it tells the ticks apart.
    final unit = DateTickUnit.values.lastWhere(
      (unit) => gridSpacing >= unit.milliseconds,
      orElse: () => DateTickUnit.millisecond,
    );
    return formatDateTick(value, unit, words);
  }
  final piLabel = usePiLabels
      ? PlotNumberFormatter.formatPi(value, gridSpacing)
      : null;
  return words.localizeNumber(
    piLabel ??
        PlotNumberFormatter.format(
          value,
          gridSpacing: gridSpacing,
          largest: largest,
        ),
  );
}
