// `id` and `visible` exist on every series type: constructor and factory
// pass-through, copyWith (including clearing an id), and equality.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

List<PlotSeries> _oneOfEach() => <PlotSeries>[
  FunctionSeries(expression: 'x'),
  ParametricSeries.family(xExpressions: const ['t'], yExpressions: const ['t']),
  PolarSeries.family(rExpressions: const ['1']),
  ImplicitSeries(expression: 'x^2 + y^2 = 9'),
  ContourSeries(expression: 'x*x + y*y'),
  NumberLineSeries(min: '0', max: '1'),
  ImageSeries(center: PlotPoint.at(0, 0), width: 1, height: 1),
  SlopeFieldSeries(expression: 'y'),
  BoxPlotSeries(
    boxes: const [
      BoxPlotItem(position: 0, min: 0, q1: 1, median: 2, q3: 3, max: 4),
    ],
  ),
  HeatmapSeries(expression: 'x', minZ: 0, maxZ: 1),
  VectorFieldSeries(dxExpression: '1', dyExpression: '0'),
  VectorSeries(vectors: [VectorItem.at(x: 0, y: 0, dx: 1, dy: 0)]),
  PointSeries(position: PlotPoint('1', '2')),
  DataSeries(data: const [Offset(0, 0)]),
  TextSeries(text: 'a', position: PlotPoint('0', '0')),
  BarChartSeries(bars: const [BarChartItem(position: 0, length: 1)]),
  HistogramSeries(bins: const [HistogramItem(min: 0, max: 1, height: 1)]),
  FrequencyPolygonSeries(points: const [FrequencyPolygonPoint(x: 0, y: 1)]),
  DotPlotSeries(dots: const [DotPlotItem(value: 0, stack: 0)]),
  RegressionSeries(data: const [Offset(0, 0), Offset(1, 1)]),
  TableSeries(
    columns: const [
      TableColumn.values('a', [1]),
    ],
  ),
  ComplexPointSeries(realExpression: '1', imaginaryExpression: '2'),
  SegmentSeries(start: PlotPoint.zero, end: const PlotPoint.at(1, 1)),
  LineSeries(point1: PlotPoint.zero, point2: const PlotPoint.at(1, 1)),
  RaySeries(origin: PlotPoint.zero, through: const PlotPoint.at(1, 1)),
  CircleSeries(center: PlotPoint.zero, radius: '1'),
  EllipseSeries(center: PlotPoint.zero, radiusX: '2', radiusY: '1'),
  RectangleSeries(center: PlotPoint.zero, width: '2', height: '1'),
  ArcSeries(
    center: PlotPoint.zero,
    radius: '1',
    startAngle: '0',
    endAngle: '1',
  ),
  PolygonSeries(
    vertices: const [
      PlotPoint.at(0, 0),
      PlotPoint.at(1, 0),
      PlotPoint.at(0, 1),
    ],
  ),
  BezierSeries(
    points: const [
      PlotPoint.at(0, 0),
      PlotPoint.at(1, 0),
      PlotPoint.at(1, 1),
      PlotPoint.at(0, 1),
    ],
  ),
  AngleSeries(
    point1: const PlotPoint.at(1, 0),
    vertex: PlotPoint.zero,
    point2: const PlotPoint.at(0, 1),
  ),
  RegionBetweenSeries(upperExpression: 'x', lowerExpression: '0'),
  ConicSeries(a: '1', c: '1', f: '-1'),
];

void main() {
  final all = _oneOfEach();

  test('the fixture covers every built-in series type', () {
    expect(
      all.map((s) => s.runtimeType).toSet(),
      SeriesRendererRegistry.builtInTypes.toSet(),
    );
  });

  test('every field takes part in equality', () {
    for (final file in Directory('lib/src/series').listSync().cast<File>()) {
      final code = file.readAsStringSync();
      for (final type
          in code.split(RegExp(r'^class ', multiLine: true)).skip(1)) {
        if (!type.contains('...baseProps]') &&
            !type.contains('...baseProps,')) {
          continue;
        }
        final props = type.substring(type.indexOf('get props =>'));
        final fields = RegExp(
          r'^  final [^;=(]+ (\w+);',
          multiLine: true,
        ).allMatches(type).map((m) => m[1]!);
        for (final field in fields) {
          expect(
            props.substring(0, props.indexOf(';')),
            matches('\\b$field\\b'),
            reason: '${file.path}: $field',
          );
        }
      }
    }
  });

  group('every series type', () {
    for (final series in all) {
      final name = series.runtimeType.toString();

      test('$name defaults to no id and visible', () {
        expect(series.id, isNull);
        expect(series.visible, isTrue);
      });

      test('$name copyWith sets, keeps and clears id and visible', () {
        // `copyWith` is declared per subtype, so it is called dynamically.
        final dynamic d = series;
        final withId = d.copyWith(id: 'a') as PlotSeries;
        expect(withId.id, 'a');
        expect(withId.visible, isTrue);
        expect(withId, isNot(series), reason: 'id is part of equality');

        final hidden =
            (withId as dynamic).copyWith(visible: false) as PlotSeries;
        expect(hidden.id, 'a', reason: 'an untouched id is kept');
        expect(hidden.visible, isFalse);
        expect(hidden, isNot(withId), reason: 'visibility is part of equality');

        final cleared =
            (hidden as dynamic).copyWith(clearId: true) as PlotSeries;
        expect(cleared.id, isNull, reason: 'clearId clears the id');
        expect(cleared.visible, isFalse);

        final intId = (d.copyWith(id: 42) as PlotSeries);
        expect(intId.id, 42);
        final symId = (d.copyWith(id: #sym) as PlotSeries);
        expect(symId.id, #sym);

        // Round trip back to the original value.
        final restored =
            (cleared as dynamic).copyWith(visible: true) as PlotSeries;
        expect(restored, series);
        expect(restored.hashCode, series.hashCode);
      });
    }
  });

  test('factories forward id and visible', () {
    final f = FunctionSeries(expression: 'x', id: 'f', visible: false);
    expect((f.id, f.visible), ('f', false));
    final p = ParametricSeries(
      xExpression: 't',
      yExpression: 't',
      id: 7,
      visible: false,
    );
    expect((p.id, p.visible), (7, false));
    final c = ComplexPointSeries(
      realExpression: '1',
      imaginaryExpression: '2',
      id: #z,
      visible: false,
    );
    expect((c.id, c.visible), (#z, false));
  });

  test('two series that differ only in id are different series', () {
    final a = FunctionSeries(expression: 'x', id: 1);
    final b = FunctionSeries(expression: 'x', id: 2);
    expect(a, isNot(b));
    expect(FunctionSeries(expression: 'x', id: 1), a);
  });
}
