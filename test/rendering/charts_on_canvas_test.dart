import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import '../support/shapes.dart';

/// The canvas shows -5 to 5 on both axes, 40 pixels for each unit.
void main() {
  group('bars, boxes and dots are where their numbers say', () {
    // Points inside of the figure, and points next to it.
    final cases = <String, (PlotSeries, List<Offset>, List<Offset>)>{
      'bars': (
        BarChartSeries(
          bars: const [
            BarChartItem(position: 1, length: 3),
            BarChartItem(position: 3, length: -2),
          ],
          barWidth: 1,
        ),
        const [Offset(1, 2.5), Offset(1.4, 0.5), Offset(3, -1.5)],
        const [Offset(1, 3.5), Offset(2, 1), Offset(3, 1), Offset(1, -1)],
      ),
      'bars on their side': (
        BarChartSeries(
          bars: const [
            BarChartItem(position: 1, length: 3),
            BarChartItem(position: 3, length: -2),
          ],
          barWidth: 1,
          vertical: false,
        ),
        const [Offset(2.5, 1), Offset(0.5, 1.4), Offset(-1.5, 3)],
        const [Offset(3.5, 1), Offset(1, 2), Offset(1, 3), Offset(-1, 1)],
      ),
      'histogram': (
        HistogramSeries(
          bins: const [
            HistogramItem(min: 0, max: 2, height: 3),
            HistogramItem(min: 2, max: 4, height: 1),
          ],
        ),
        const [Offset(1, 2.5), Offset(3, 0.5)],
        const [Offset(3, 2), Offset(1, 3.5), Offset(-1, 1)],
      ),
      'histogram on its side': (
        HistogramSeries(
          bins: const [
            HistogramItem(min: 0, max: 2, height: 3),
            HistogramItem(min: 2, max: 4, height: 1),
          ],
          vertical: false,
        ),
        const [Offset(2.5, 1), Offset(0.5, 3)],
        const [Offset(2, 3), Offset(3.5, 1), Offset(1, -1)],
      ),
      'box on its side': (
        BoxPlotSeries(
          boxes: const [
            BoxPlotItem(position: 2, min: -4, q1: -1, median: 0, q3: 1, max: 4),
          ],
          vertical: false,
        ),
        const [Offset(-0.5, 2), Offset(-3, 2), Offset(3, 2)],
        const [Offset(2, 0), Offset(2, -3), Offset(4.5, 2)],
      ),
      'frequency polygon': (
        FrequencyPolygonSeries(
          points: const [
            FrequencyPolygonPoint(x: 1, y: 2),
            FrequencyPolygonPoint(x: 3, y: 2),
          ],
        ),
        const [Offset(2, 2), Offset(1, 1), Offset(3, 1)],
        const [Offset(2, 3), Offset(4, 2)],
      ),
      'open frequency polygon': (
        FrequencyPolygonSeries(
          points: const [
            FrequencyPolygonPoint(x: 1, y: 2),
            FrequencyPolygonPoint(x: 3, y: 2),
          ],
          closeAtBaseline: false,
        ),
        const [Offset(2, 2)],
        const [Offset(1, 1), Offset(3, 1)],
      ),
      'dots': (
        DotPlotSeries(
          dots: const [
            DotPlotItem(value: 1, stack: 0),
            DotPlotItem(value: 1, stack: 2),
          ],
          stackSpacing: 1.5,
          style: const SeriesStyle(pointShape: PointShape.square),
        ),
        const [Offset(1, 0), Offset(1, 3)],
        const [Offset(1, 1.5), Offset(2, 0)],
      ),
      'polar points': (
        PolarSeries.points(
          points: const [math.Point(0, 3), math.Point(math.pi / 2, 3)],
        ),
        // The line between them is straight.
        const [Offset(3, 0), Offset(0, 3), Offset(1.5, 1.5)],
        const [Offset(3, 3), Offset(0, 0)],
      ),
      'computed table column': (
        TableSeries(
          columns: const [
            TableColumn.values('x', [0, 0, 0]),
            TableColumn.expression('y', '2*x - 1'),
          ],
        ),
        const [Offset(0, -1), Offset(1, 1), Offset(2, 3)],
        const [Offset(1, 3), Offset(3, 4)],
      ),
    };
    for (final MapEntry(key: name, value: (series, inside, outside))
        in cases.entries) {
      test(name, () async {
        for (final point in inside) {
          expect(await inkAt(series, point), greaterThan(0), reason: '$point');
        }
        for (final point in outside) {
          expect(await inkAt(series, point), 0, reason: '$point');
        }
      });
    }
  });

  group('number line', () {
    final line = NumberLineSeries(min: '-2', max: '2', maxInclusive: true);

    test('is drawn between its ends', () async {
      expect(await inkAt(line, Offset.zero), greaterThan(0));
      expect(await inkAt(line, const Offset(-4, 0)), 0);
      expect(await inkAt(line, const Offset(4, 0)), 0);
    });

    test('has a full dot at an end that belongs to it, else a ring', () async {
      expect(await colorAt(line, const Offset(2, 0)), const Color(0xFF0000FF));
      expect(
        await colorAt(line, const Offset(-2, 0)),
        PlotTheme.light().backgroundColor,
      );
      expect(await inkAt(line, const Offset(-2, 0)), greaterThan(0));
    });

    test('without an end runs to the edge', () async {
      final ray = NumberLineSeries(min: '1');
      expect(await inkAt(ray, const Offset(4.9, 0)), greaterThan(0));
      expect(await inkAt(ray, const Offset(-1, 0)), 0);
    });
  });

  group('dashes leave gaps', () {
    for (final MapEntry(key: name, value: build)
        in <String, PlotSeries Function(List<double>?)>{
          'function': (dash) =>
              FunctionSeries(expression: 'x', dashPattern: dash),
          'parametric curve': (dash) => ParametricSeries(
            xExpression: '3*cos(t)',
            yExpression: '3*sin(t)',
            dashPattern: dash,
          ),
          'polar curve': (dash) =>
              PolarSeries(rExpression: '3', dashPattern: dash),
          'polar points': (dash) => PolarSeries.points(
            points: const [math.Point(0, 4), math.Point(math.pi, 4)],
            dashPattern: dash,
          ),
          'histogram': (dash) => HistogramSeries(
            bins: const [HistogramItem(min: -3, max: 3, height: 3)],
            style: const SeriesStyle(fillOpacity: 0),
            dashPattern: dash,
          ),
          'bar': (dash) => BarChartSeries(
            bars: const [BarChartItem(position: 0, length: 4)],
            style: const SeriesStyle(fillOpacity: 0),
            dashPattern: dash,
          ),
        }.entries) {
      test('of a $name', () async {
        Future<int> ink(List<double>? dash) =>
            inkAt(build(dash), Offset.zero, reach: 190);
        final solid = await ink(null);
        // An odd pattern is repeated, so 6 on, 3 off, 3 on, 6 off, 3 on, 3 off.
        expect(await ink([6, 6]), inInclusiveRange(solid * 0.3, solid * 0.75));
        expect(
          await ink([6, 3, 3]),
          inInclusiveRange(solid * 0.3, solid * 0.75),
        );
        expect(await ink([0]), closeTo(solid, 5), reason: 'no dash at all');
      });
    }
  });

  test('an area under a curve in two parts leaves the gap empty', () async {
    for (final formula in [
      '{x < -1: 2; x > 1: 2}',
      // Its pole at 0 cuts it in two.
      '{x < 0: 2; x > 0: 2 + 0.01/x}',
    ]) {
      final series = FunctionSeries(
        expression: formula,
        areaFill: PlotAreaFill(),
      );
      expect(await inkAt(series, const Offset(-3, 1)), 25, reason: formula);
      expect(await inkAt(series, const Offset(3, 1)), 25, reason: formula);
      expect(await inkAt(series, const Offset(3, -1)), 0, reason: formula);
      expect(await inkAt(series, const Offset(3, 3)), 0, reason: formula);
    }
    final gap = FunctionSeries(
      expression: '{x < -1: 2; x > 1: 2}',
      areaFill: PlotAreaFill(),
    );
    expect(await inkAt(gap, const Offset(0, 1)), 0);
  });

  test('text stands on the side of its point that textAlign says', () async {
    Future<(bool, bool)> sides(TextAlign align) async {
      final text = TextSeries(
        text: 'mmmm',
        position: PlotPoint.zero,
        textAlign: align,
      );
      return (
        await inkAt(text, const Offset(-0.5, 0), reach: 5) > 0,
        await inkAt(text, const Offset(0.5, 0), reach: 5) > 0,
      );
    }

    expect(await sides(TextAlign.left), (false, true));
    expect(await sides(TextAlign.right), (true, false));
    expect(await sides(TextAlign.center), (true, true));
  });

  group('a pointer finds the nearest point', () {
    final cases = <String, (PlotSeries, Offset, Offset)>{
      'of a parametric curve': (
        ParametricSeries(xExpression: '3*cos(t)', yExpression: '3*sin(t)'),
        const Offset(3.1, 0),
        const Offset(3, 0),
      ),
      'of a polar curve': (
        PolarSeries(rExpression: '3'),
        const Offset(0, 3.1),
        const Offset(0, 3),
      ),
      'of polar points': (
        PolarSeries.points(
          points: const [math.Point(0, 3), math.Point(math.pi / 2, 3)],
        ),
        const Offset(0.1, 2.9),
        const Offset(0, 3),
      ),
    };
    for (final MapEntry(key: name, value: (series, pointer, expected))
        in cases.entries) {
      test(name, () {
        final snap = snapShape(series, pointer);
        expect(snap.x, closeTo(expected.dx, 0.02));
        expect(snap.y, closeTo(expected.dy, 0.02));
      });
    }

    test('and none that is far away', () {
      final points = PolarSeries.points(points: const [math.Point(0, 3)]);
      expect(() => snapShape(points, const Offset(-3, 0)), throwsA(anything));
    });
  });
}
