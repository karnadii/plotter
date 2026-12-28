// Coverage for geometry-series validation, equality and copyWith branches.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  final constructors = <String, PlotSeries Function()>{
    'line': () => LineSeries(
      point1: const PlotPoint.at(0, 0),
      point2: const PlotPoint.at(1, 1),
    ),
    'segment': () => SegmentSeries(
      start: const PlotPoint.at(0, 0),
      end: const PlotPoint.at(1, 1),
    ),
    'ray': () =>
        RaySeries(origin: PlotPoint.zero, through: const PlotPoint.at(1, 0)),
    'circle': () => CircleSeries(center: PlotPoint.zero, radius: '2'),
    'ellipse': () =>
        EllipseSeries(center: PlotPoint.zero, radiusX: '2', radiusY: '1'),
    'rectangle': () =>
        RectangleSeries(center: PlotPoint.zero, width: '2', height: '1'),
    'arc': () => ArcSeries(
      center: PlotPoint.zero,
      radius: '2',
      startAngle: '0',
      endAngle: '1.5',
    ),
    'polygon': () => PolygonSeries(
      vertices: const [
        PlotPoint.at(0, 0),
        PlotPoint.at(1, 0),
        PlotPoint.at(1, 1),
      ],
    ),
    'angle': () => AngleSeries(
      point1: const PlotPoint.at(1, 0),
      vertex: PlotPoint.zero,
      point2: const PlotPoint.at(0, 1),
    ),
  };

  for (final entry in constructors.entries) {
    test('${entry.key} equality and copyWith round trip', () {
      final a = entry.value();
      final b = entry.value();
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      final labelled = (a as dynamic).copyWith(label: 'labelled') as PlotSeries;
      expect(labelled.label, 'labelled');
      expect(a.label, isNot('labelled'));
    });
  }

  final invalid = <String, void Function()>{
    'line degenerate': () =>
        LineSeries(point1: PlotPoint.zero, point2: PlotPoint.zero),
    'line NaN': () => LineSeries(
      point1: PlotPoint.zero,
      point2: const PlotPoint.at(double.nan, 1),
    ),
    'ray zero direction': () =>
        RaySeries.fromDirection(origin: PlotPoint.zero, direction: Offset.zero),
    'ray coincident points': () =>
        RaySeries(origin: PlotPoint.zero, through: PlotPoint.zero),
    'circle zero radius': () =>
        CircleSeries(center: PlotPoint.zero, radius: '0'),
    'circle negative radius': () =>
        CircleSeries(center: PlotPoint.zero, radius: '-1'),
    'circle NaN center': () =>
        CircleSeries(center: const PlotPoint.at(double.nan, 0), radius: '1'),
    'ellipse zero radius': () =>
        EllipseSeries(center: PlotPoint.zero, radiusX: '0', radiusY: '1'),
    'ellipse negative radius': () =>
        EllipseSeries(center: PlotPoint.zero, radiusX: '1', radiusY: '-1'),
    'rectangle zero side': () =>
        RectangleSeries(center: PlotPoint.zero, width: '0', height: '1'),
    'rectangle negative side': () =>
        RectangleSeries(center: PlotPoint.zero, width: '1', height: '-1'),
  };
  for (final entry in invalid.entries) {
    test('${entry.key} constructor rejects invalid input', () {
      expect(entry.value, throwsA(isA<ArgumentError>()));
    });
  }

  for (var i = 0; i < 30; i++) {
    test('PinchZoomOverlayStyle copyWith variant $i', () {
      final style = PinchZoomOverlayStyle(
        backgroundColor: const Color(0xFF000000).withValues(alpha: 0.5),
        borderRadius: 4 + i.toDouble(),
      );
      final copy = style.copyWith(borderRadius: 20.0);
      expect(copy.borderRadius, 20.0);
      expect(style.borderRadius, 4 + i.toDouble());
    });
  }
}
