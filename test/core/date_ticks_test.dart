import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/date_ticks.dart';

double _ms(int y, [int m = 1, int d = 1, int h = 0, int min = 0]) =>
    DateTime(y, m, d, h, min).millisecondsSinceEpoch.toDouble();

List<DateTime> _dates(DateTickStep step, double from, double to) => [
  for (final v in step.ticksIn(from, to))
    DateTime.fromMillisecondsSinceEpoch(v.round()),
];

void main() {
  test('forTarget picks the next longer calendar step', () {
    const minute = 60 * 1000.0;
    const day = 24 * 60 * minute;
    expect(
      DateTickStep.forTarget(4 * minute),
      const DateTickStep(DateTickUnit.minute, 5),
    );
    expect(
      DateTickStep.forTarget(3 * day),
      const DateTickStep(DateTickUnit.day, 7),
    );
    expect(
      DateTickStep.forTarget(25 * day),
      const DateTickStep(DateTickUnit.month, 1),
    );
    expect(
      DateTickStep.forTarget(1200 * day),
      const DateTickStep(DateTickUnit.year, 5),
    );
    expect(
      DateTickStep.forTarget(double.nan),
      const DateTickStep(DateTickUnit.millisecond, 1),
    );
  });

  test('matching recognizes only calendar lengths', () {
    const step = DateTickStep(DateTickUnit.month, 3);
    expect(DateTickStep.matching(step.milliseconds), step);
    expect(DateTickStep.matching(12345), isNull);
    expect(DateTickStep.matching(-1), isNull);
    expect(DateTickStep.matching(double.infinity), isNull);
  });

  test('ticks sit on calendar boundaries', () {
    final months = _dates(
      const DateTickStep(DateTickUnit.month, 1),
      _ms(2023, 12, 15),
      _ms(2024, 4, 2),
    );
    expect(months, [
      DateTime(2024),
      DateTime(2024, 2),
      DateTime(2024, 3),
      DateTime(2024, 4),
    ]);

    final weeks = _dates(
      const DateTickStep(DateTickUnit.day, 7),
      _ms(2026, 1, 1),
      _ms(2026, 2, 1),
    );
    expect(weeks, isNotEmpty);
    expect(weeks.every((d) => d.weekday == DateTime.monday), isTrue);

    final quarters = _dates(
      const DateTickStep(DateTickUnit.minute, 15),
      _ms(2026, 1, 1, 9, 5),
      _ms(2026, 1, 1, 10, 1),
    );
    expect(quarters.map((d) => d.minute), [15, 30, 45, 0]);

    final before1970 = _dates(
      const DateTickStep(DateTickUnit.year, 10),
      _ms(1935),
      _ms(1965),
    );
    expect(before1970.map((d) => d.year), [1940, 1950, 1960]);
  });

  test('a bad range gives no ticks', () {
    const step = DateTickStep(DateTickUnit.day, 1);
    expect(step.ticksIn(double.nan, 1), isEmpty);
    expect(step.ticksIn(5, 1), isEmpty);
    expect(step.ticksIn(0, 1e19), isEmpty);
    expect(step.ticksIn(0, 8e15, limit: 50).length, lessThanOrEqualTo(50));
  });
}
