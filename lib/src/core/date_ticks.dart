/// Calendar steps for date axes.
///
/// A date axis maps milliseconds since the epoch, so evenly spaced multiples
/// of a round number of milliseconds land at arbitrary times of day, and
/// months and years have no fixed length at all. These steps place ticks where
/// a person expects them: on whole seconds, hours, local midnights, Mondays,
/// the first of the month and the first of January.
library;

import 'dart:math' as math;

/// Calendar unit of a [DateTickStep].
enum DateTickUnit {
  /// One millisecond.
  millisecond(1),

  /// One second.
  second(1000),

  /// One minute.
  minute(60 * 1000),

  /// One hour.
  hour(60 * 60 * 1000),

  /// One local day.
  day(24 * 60 * 60 * 1000),

  /// One calendar month. The nominal length is 30 days.
  month(30 * 24 * 60 * 60 * 1000),

  /// One calendar year. The nominal length is 365 days.
  year(365 * 24 * 60 * 60 * 1000);

  const DateTickUnit(this.milliseconds);

  /// Nominal length, used to compare a step with the space on screen.
  final int milliseconds;
}

/// Every [count] of [unit], aligned to the local calendar.
final class DateTickStep {
  /// Creates a calendar step.
  const DateTickStep(this.unit, this.count);

  /// Calendar unit that is counted.
  final DateTickUnit unit;

  /// Number of units between two ticks.
  final int count;

  /// Largest millisecond value that [DateTime] accepts, either sign.
  static const double maxEpochMilliseconds = 8640000000000000.0;

  static final List<DateTickStep> _ladder = [
    for (final n in [1, 2, 5, 10, 20, 50, 100, 200, 500])
      DateTickStep(DateTickUnit.millisecond, n),
    for (final n in [1, 2, 5, 10, 15, 30]) DateTickStep(DateTickUnit.second, n),
    for (final n in [1, 2, 5, 10, 15, 30]) DateTickStep(DateTickUnit.minute, n),
    for (final n in [1, 2, 3, 6, 12]) DateTickStep(DateTickUnit.hour, n),
    for (final n in [1, 2, 7, 14]) DateTickStep(DateTickUnit.day, n),
    for (final n in [1, 2, 3, 6]) DateTickStep(DateTickUnit.month, n),
  ];

  /// Nominal length in milliseconds. A month counts as 30 days and a year as
  /// 365, so this identifies the step but must not be added to a date.
  double get milliseconds => unit.milliseconds.toDouble() * count;

  /// The shortest calendar step of at least [target] milliseconds.
  static DateTickStep forTarget(double target) {
    if (!target.isFinite || target <= 1) return _ladder.first;
    for (final step in _ladder) {
      if (step.milliseconds >= target) return step;
    }
    final years = target / DateTickUnit.year.milliseconds;
    if (years <= 1) return const DateTickStep(DateTickUnit.year, 1);
    final base = math
        .pow(10, (math.log(years) / math.ln10 - 1e-12).floor())
        .toInt();
    for (final mantissa in const [1, 2, 5, 10]) {
      if (mantissa * base >= years) {
        return DateTickStep(DateTickUnit.year, mantissa * base);
      }
    }
    return DateTickStep(DateTickUnit.year, 10 * base);
  }

  /// The calendar step whose nominal length is exactly [spacing], or `null`
  /// when [spacing] is some other number of milliseconds.
  static DateTickStep? matching(double spacing) {
    if (!spacing.isFinite || spacing <= 0) return null;
    final step = forTarget(spacing);
    return step.milliseconds == spacing ? step : null;
  }

  /// Tick positions inside `[min, max]`, in milliseconds since the epoch.
  ///
  /// Returns at most [limit] ticks, and none for a range outside the dates
  /// that [DateTime] can represent.
  List<double> ticksIn(double min, double max, {int limit = 10000}) {
    if (!min.isFinite || !max.isFinite || max < min) return const [];
    if (min.abs() > maxEpochMilliseconds || max.abs() > maxEpochMilliseconds) {
      return const [];
    }
    final out = <double>[];
    var index = 0;
    while (out.length < limit) {
      final value = _tickAt(min, index++).millisecondsSinceEpoch.toDouble();
      if (value > max) break;
      if (value >= min) out.add(value);
      // Two guards against a step that cannot leave the start: the walk is
      // bounded, and a date past the representable range ends it.
      if (index > limit + 32 || value.abs() >= maxEpochMilliseconds) break;
    }
    return out;
  }

  DateTime _tickAt(double min, int index) {
    final d = DateTime.fromMillisecondsSinceEpoch(min.floor());
    switch (unit) {
      case DateTickUnit.millisecond:
      case DateTickUnit.second:
      case DateTickUnit.minute:
        // Anchored to the top of the local hour, so 15-minute ticks read
        // :00, :15, :30 and :45 in every time zone.
        final hour = DateTime(d.year, d.month, d.day, d.hour);
        final step = milliseconds.round();
        final first = d.difference(hour).inMilliseconds ~/ step;
        return hour.add(Duration(milliseconds: (first + index) * step));
      case DateTickUnit.hour:
        return DateTime(
          d.year,
          d.month,
          d.day,
          (d.hour ~/ count + index) * count,
        );
      case DateTickUnit.day:
        // Whole weeks start on Monday; 1970-01-05 was one.
        final anchor = count % 7 == 0 ? 4 : 0;
        final dayNumber =
            DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
            DateTickUnit.day.milliseconds;
        final first = ((dayNumber - anchor) / count).floor() * count + anchor;
        return DateTime(1970, 1, 1 + first + index * count);
      case DateTickUnit.month:
        final month = (d.month - 1) ~/ count * count + index * count;
        return DateTime(d.year, 1 + month);
      case DateTickUnit.year:
        return DateTime((d.year / count).floor() * count + index * count);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is DateTickStep && other.unit == unit && other.count == count;

  @override
  int get hashCode => Object.hash(unit, count);

  @override
  String toString() => 'DateTickStep(${unit.name}, $count)';
}
