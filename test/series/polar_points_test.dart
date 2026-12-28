// PolarSeries.points must take part in series identity and visibility like
// every other constructor: a series that cannot be given an `id` cannot keep a
// stable selection, and one that cannot be hidden cannot be toggled.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  test('PolarSeries.points accepts id and visible', () {
    final series = PolarSeries.points(
      points: const [Point(0, 1), Point(1, 2)],
      id: 'ring',
      visible: false,
    );
    expect(series.id, 'ring');
    expect(series.visible, isFalse);
  });

  test('two points-form series with the same id are the same series', () {
    final a = PolarSeries.points(points: const [Point(0, 1)], id: 'r');
    final b = PolarSeries.points(points: const [Point(0, 2)], id: 'r');
    expect(a.sameSeriesAs(b), isTrue);
  });

  test('visible defaults to true', () {
    expect(PolarSeries.points(points: const [Point(0, 1)]).visible, isTrue);
  });

  test('copyWith keeps id and visible on a points-form series', () {
    final series = PolarSeries.points(
      points: const [Point(0, 1), Point(1, 2)],
      id: 'ring',
      visible: false,
    );
    final copy = series.copyWith(label: 'renamed');
    expect(copy.id, 'ring');
    expect(copy.visible, isFalse);
    expect(copy.label, 'renamed');
    expect(series.copyWith(visible: true).visible, isTrue);
    expect(series.copyWith(clearId: true).id, isNull);
  });
}
