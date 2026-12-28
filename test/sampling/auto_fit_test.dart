import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import '../support/fit.dart';

FunctionSeries _f(String expression, {String? from, String? to}) =>
    FunctionSeries(expression: expression, xMin: from, xMax: to);

/// The bounds of [view] as `[xMin, xMax, yMin, yMax]`.
List<double> _bounds(ViewportSpec? view) => [
  view!.xMin,
  view.xMax,
  view.yMin,
  view.yMax,
];

Matcher _near(List<double> bounds) =>
    equals([for (final b in bounds) closeTo(b, 1e-6)]);

void main() {
  group('a series with a place of its own is shown whole, with some room', () {
    // Each figure reaches from 0 to 10 and from 0 to 20 unless noted.
    const all = [-1.0, 11.0, -2.0, 22.0];
    final cases = <String, (PlotSeries, List<double>)>{
      'data': (
        DataSeries(data: const [Offset(0, 20), Offset(10, 0), Offset(5, 5)]),
        all,
      ),
      'moved data': (
        DataSeries(
          data: const [Offset(0, 0), Offset(1, 1)],
          transform: const DataSeriesTransform(
            scale: Offset(10, 20),
            translation: Offset(100, 0),
          ),
        ),
        [99, 111, -2, 22],
      ),
      'segment': (
        SegmentSeries(
          start: PlotPoint.zero,
          end: const PlotPoint('10', '2*10'),
        ),
        all,
      ),
      'polygon': (
        PolygonSeries(
          vertices: const [
            PlotPoint.zero,
            PlotPoint.at(10, 5),
            PlotPoint.at(3, 20),
          ],
        ),
        all,
      ),
      'circle': (
        CircleSeries(center: const PlotPoint.at(5, 10), radius: '5'),
        [-1, 11, 4, 16],
      ),
      'ellipse': (
        EllipseSeries(
          center: const PlotPoint.at(5, 10),
          radiusX: '5',
          radiusY: '10',
        ),
        all,
      ),
      'rectangle': (
        RectangleSeries(
          center: const PlotPoint.at(5, 10),
          width: '10',
          height: '20',
        ),
        all,
      ),
      'arc': (
        ArcSeries(
          center: PlotPoint.zero,
          radius: '10',
          startAngle: '0',
          endAngle: 'pi/2',
        ),
        [-1, 11, -1, 11],
      ),
      'angle': (
        AngleSeries(
          point1: const PlotPoint.at(10, 0),
          vertex: PlotPoint.zero,
          point2: const PlotPoint.at(0, 20),
          radius: '1',
        ),
        all,
      ),
      'image': (
        ImageSeries(center: const PlotPoint.at(5, 10), width: 10, height: 20),
        all,
      ),
      'vectors': (
        VectorSeries(vectors: [VectorItem.at(x: 0, y: 0, dx: 10, dy: 20)]),
        all,
      ),
      'complex numbers': (
        ComplexPointSeries.family(
          realExpressions: const ['0', '10'],
          imaginaryExpressions: const ['0', '20'],
        ),
        all,
      ),
      'parametric curve': (
        ParametricSeries(
          xExpression: '5+5*cos(t)',
          yExpression: '10+10*sin(t)',
        ),
        all,
      ),
      'polar curve': (PolarSeries(rExpression: '10'), [-12, 12, -12, 12]),
      'bars': (
        BarChartSeries(
          bars: [
            BarChartItem(position: 0.5, length: 20),
            BarChartItem(position: 9.5, length: 4),
          ],
          barWidth: 1,
        ),
        all,
      ),
      'bars on their side': (
        BarChartSeries(
          bars: [
            BarChartItem(position: 0.5, length: 10),
            BarChartItem(position: 19.5, length: 4),
          ],
          barWidth: 1,
          vertical: false,
        ),
        all,
      ),
      'boxes': (
        BoxPlotSeries(
          boxes: const [
            BoxPlotItem(
              position: 5,
              min: 1,
              q1: 2,
              median: 3,
              q3: 4,
              max: 5,
              outliers: [0, 20],
            ),
          ],
          boxWidth: 10,
        ),
        all,
      ),
      'table': (
        TableSeries(
          columns: [
            TableColumn.values('a', [for (var i = 0; i <= 10; i++) i * 2.0]),
          ],
        ),
        all,
      ),
      'regression': (
        RegressionSeries(
          data: const [Offset(0, 0), Offset(5, 10), Offset(10, 20)],
        ),
        all,
      ),
      'regression with data off the line': (
        RegressionSeries(
          data: const [
            Offset(0, 10),
            Offset(5, 20),
            Offset(5, 0),
            Offset(10, 10),
          ],
          showResiduals: true,
        ),
        all,
      ),
      'boxes on their side': (
        BoxPlotSeries(
          boxes: const [
            BoxPlotItem(position: 10, min: 0, q1: 2, median: 3, q3: 4, max: 10),
          ],
          boxWidth: 20,
          vertical: false,
        ),
        all,
      ),
      'histogram': (
        HistogramSeries(
          bins: const [
            HistogramItem(min: 0, max: 5, height: 20),
            HistogramItem(min: 5, max: 10, height: 4),
          ],
        ),
        all,
      ),
      'histogram on its side': (
        HistogramSeries(
          bins: const [
            HistogramItem(min: 0, max: 10, height: 10),
            HistogramItem(min: 10, max: 20, height: 4),
          ],
          vertical: false,
        ),
        all,
      ),
      'frequency polygon': (
        FrequencyPolygonSeries(
          points: const [
            FrequencyPolygonPoint(x: 0, y: 5),
            FrequencyPolygonPoint(x: 10, y: 20),
          ],
        ),
        all,
      ),
      'frequency polygon above its baseline': (
        FrequencyPolygonSeries(
          points: const [
            FrequencyPolygonPoint(x: 0, y: 10),
            FrequencyPolygonPoint(x: 10, y: 20),
          ],
          closeAtBaseline: false,
        ),
        [-1, 11, 9, 21],
      ),
      'dots': (
        DotPlotSeries(
          dots: const [
            DotPlotItem(value: 0, stack: 0),
            DotPlotItem(value: 10, stack: 0),
            DotPlotItem(value: 10, stack: 4),
          ],
          stackSpacing: 5,
        ),
        all,
      ),
      'number line': (
        NumberLineSeries(min: '0', max: '10', yLevel: '5'),
        [-1, 11, 3.8, 6.2],
      ),
      'number line far away': (
        NumberLineSeries(min: '1000', max: '1001'),
        [999.9, 1001.1, -1.2, 1.2],
      ),
    };
    for (final MapEntry(key: name, value: (series, bounds)) in cases.entries) {
      test(name, () => expect(_bounds(fitSeries([series])), _near(bounds)));
    }

    test('something undefined is left out', () {
      final view = fitSeries([
        DataSeries(data: const [Offset(0, 0), Offset(10, 20)]),
        CircleSeries(center: const PlotPoint('0/0', '1'), radius: '100'),
      ]);
      expect(_bounds(view), _near(all));
    });

    test('a lone point sits in the usual view', () {
      final view = fitSeries([
        PointSeries(position: const PlotPoint('3', '4')),
      ]);
      expect((view!.xMin, view.xMax), (-10, 10));
      expect(view.yMin < 4 && view.yMax > 4, isTrue);
    });

    test('a figure that follows a parameter', () {
      ViewportSpec fit(double a) => fitSeries([
        PolarSeries(rExpression: 'theta', thetaMax: 'a'),
      ], parameters: PlotParameters({'a': a}))!;
      expect(fit(12).xMax, greaterThan(2 * fit(3).xMax));
    });
  });

  group('functions', () {
    test('get the view around the origin, with equal units', () {
      for (final formula in ['sin(x)', 'x^2', 'x^3', 'e^x', '1/x', 'x', '3']) {
        final view = fitSeries([_f(formula)])!;
        expect((view.xMin, view.xMax), (-10, 10), reason: formula);
        expect(view.yMin, -view.yMax, reason: formula);
        expect(view.yMax, inInclusiveRange(2, 12), reason: formula);
        expect(view.lockAspectRatio, isTrue, reason: formula);
      }
    });

    test('that are not seen well there are followed by the y axis', () {
      final wide = fitSeries([_f('100*sin(x)')])!;
      expect(wide.yMax, closeTo(120, 0.5));
      expect(wide.lockAspectRatio, isFalse);
      final flat = fitSeries([_f('0.01*sin(x)')])!;
      expect(flat.yMax, closeTo(0.012, 1e-4));
      final far = fitSeries([_f('x^2+50')])!;
      expect((far.yMin, far.yMax), (40, 160));
    });

    test('over a given x range are followed by the y axis', () {
      final view = SyncExpressionSampler().fit(
        PlotSampleRequest(
          spec: PlotSpec(series: [_f('x^2')]),
          config: ResolvedConfig(),
          panZoom: const PanZoom(),
          size: const Size(400, 300),
          revision: 1,
        ),
        viewport: const ViewportSpec(xMin: 0, xMax: 5),
      );
      expect(_bounds(view), _near([0, 5, -2.5, 27.5]));
      expect(view!.lockAspectRatio, isFalse);
    });

    test('with a pole keep their bend in view', () {
      ViewportSpec over(String formula, double from, double to) =>
          SyncExpressionSampler().fit(
            PlotSampleRequest(
              spec: PlotSpec(series: [_f(formula)]),
              config: ResolvedConfig(),
              panZoom: const PanZoom(),
              size: const Size(400, 300),
              revision: 1,
            ),
            viewport: ViewportSpec(xMin: from, xMax: to),
          )!;
      for (final (formula, from, to) in [
        ('1/x', -4.0, 4.0),
        ('tan(x)', 0.0, 6.0),
        ('tan(x)', -2.0, 9.0),
        ('1/x^2', -3.0, 3.1),
        ('x/(x-1)', -5.0, 5.0),
      ]) {
        final view = over(formula, from, to);
        expect(view.yMax, inInclusiveRange(1, 20), reason: formula);
        expect(view.yMin, inInclusiveRange(-20, 0), reason: formula);
      }
      // A peak is no pole, however narrow it is.
      expect(over('100*e^(-50*x^2)', -4, 4).yMax, closeTo(110, 1));
      expect(over('e^x', 0, 5).yMax, closeTo(1.1 * math.exp(5), 1));
    });

    test('with ends of their own are shown from end to end', () {
      final view = fitSeries([_f('100*sqrt(x)', from: '0', to: '4')])!;
      expect((view.xMin, view.xMax), (0, 4));
      expect(view.yMax, closeTo(220, 1));
    });

    test('follow the data they are drawn with', () {
      final data = DataSeries(data: const [Offset(100, 50), Offset(200, 90)]);
      final line = fitSeries([data, _f('x/2')])!;
      expect((line.xMin, line.xMax), (90, 210));
      expect(line.yMax, closeTo(105 + 6, 1));
      final wild = fitSeries([data, _f('x^3')])!;
      expect(wild.yMax, lessThan(200));
    });

    test('share the usual view with shapes', () {
      final view = fitSeries([
        _f('x'),
        CircleSeries(center: const PlotPoint.at(20, 0), radius: '5'),
      ])!;
      expect(view.xMin, -10);
      expect(view.xMax, closeTo(28.5, 1e-9), reason: 'room next to the circle');
      expect(view.lockAspectRatio, isTrue);
    });

    test('and regions between them', () {
      final view = fitSeries([
        RegionBetweenSeries(
          upperExpression: '300',
          lowerExpression: '100',
          xMin: '0',
          xMax: '50',
        ),
      ])!;
      expect(_bounds(view), _near([0, 50, 80, 320]));
    });
  });

  group('series that fill any view', () {
    test('get the usual one', () {
      for (final series in [
        HeatmapSeries(expression: '1000*x'),
        ContourSeries(expression: 'x^2+y^2'),
        ImplicitSeries(expression: 'x=y^2'),
        VectorFieldSeries(dxExpression: 'x', dyExpression: 'y'),
        SlopeFieldSeries(expression: 'x'),
        LineSeries(point1: PlotPoint.zero, point2: const PlotPoint.at(1, 1)),
      ]) {
        final view = fitSeries([series])!;
        expect((view.xMin, view.xMax), (-10, 10), reason: '$series');
        expect(view.lockAspectRatio, isTrue, reason: '$series');
      }
    });

    test('get a wider one when they are far away', () {
      ViewportSpec fit(PlotSeries series) => fitSeries([series])!;
      final cases = <PlotSeries, Matcher>{
        LineSeries(
          point1: const PlotPoint.at(50, 0),
          point2: const PlotPoint.at(50, 1),
        ): equals([
          -10,
          closeTo(56, 1e-9),
        ]),
        RaySeries(
          origin: const PlotPoint.at(100, 0),
          through: const PlotPoint.at(101, 0),
        ): equals([
          -10,
          closeTo(138.5, 1e-9),
        ]),
        NumberLineSeries(min: '100'): equals([-10, closeTo(138.5, 1e-9)]),
        NumberLineSeries(max: '-100'): equals([closeTo(-138.5, 1e-9), 10]),
      };
      for (final MapEntry(key: series, value: range) in cases.entries) {
        final view = fit(series);
        expect([view.xMin, view.xMax], range, reason: '$series');
      }
      final slanted = fit(
        LineSeries(
          point1: const PlotPoint.at(0, 100),
          point2: const PlotPoint.at(1, 101),
        ),
      );
      // It comes next to the origin at (-50, 50).
      expect(slanted.xMin, lessThan(-60));
      expect(slanted.yMax, greaterThan(60));
    });

    test('and lead through it get the usual one', () {
      for (final series in [
        RaySeries(
          origin: const PlotPoint.at(100, 0),
          through: const PlotPoint.at(99, 0),
        ),
        NumberLineSeries(min: '2'),
        NumberLineSeries(max: '2'),
      ]) {
        final view = fitSeries([series])!;
        expect((view.xMin, view.xMax), (-10, 10), reason: '$series');
      }
    });
  });

  group('the right axis', () {
    test('has no say about the left one', () {
      final view = fitSeries([
        _f('sin(x)'),
        DataSeries(
          data: const [Offset(60, 600), Offset(80, 800)],
          yAxis: YAxisSide.right,
        ),
      ])!;
      expect(view.xMax, 82);
      expect(view.yMax, lessThan(10));
    });

    test('alone still moves the x axis', () {
      final view = fitSeries([
        DataSeries(
          data: const [Offset(60, 600), Offset(80, 800)],
          yAxis: YAxisSide.right,
        ),
      ])!;
      expect((view.xMin, view.xMax), (58, 82));
    });
  });

  group('log axes', () {
    test('ignore what they cannot show and leave even room', () {
      final view = fitSeries([
        DataSeries(
          data: const [
            Offset(1, 0),
            Offset(2, -5),
            Offset(3, 1),
            Offset(4, 1e10),
          ],
        ),
      ], scale: const ScaleSpec(yScale: ScaleType.logarithmic))!;
      expect(view.yMin, closeTo(0.1, 1e-9));
      expect(view.yMax, closeTo(1e11, 1));
    });

    test('follow a function over all decades', () {
      final view = fitSeries([
        _f('10^x'),
      ], scale: const ScaleSpec(yScale: ScaleType.logarithmic))!;
      expect(view.yMin, closeTo(1e-12, 1e-14));
      expect(view.yMax, closeTo(1e12, 1e6));
    });

    test('start at a positive x', () {
      final view = fitSeries([
        _f('x'),
      ], scale: const ScaleSpec(xScale: ScaleType.logarithmic))!;
      expect(view.xMin, closeTo(0.1, 1e-12));
      expect(view.xMax, closeTo(100, 1e-9));
    });
  });

  group('equal units', () {
    final shape = CircleSeries(center: PlotPoint.zero, radius: '1');
    final data = DataSeries(data: const [Offset(0, 0), Offset(1, 500)]);

    test('for shapes and not for data', () {
      expect(fitSeries([shape])!.lockAspectRatio, isTrue);
      expect(fitSeries([data])!.lockAspectRatio, isFalse);
    });

    test('unless the host decides', () {
      expect(
        fitSeries([shape], lockAspectRatio: false)!.lockAspectRatio,
        isFalse,
      );
      expect(fitSeries([data], lockAspectRatio: true)!.lockAspectRatio, isTrue);
    });
  });

  group('without a formula parser', () {
    PlotFrame frame(List<SampledSeries> series) =>
        PlotFrame(series: series, revision: 0);
    SampledCurveSeries curve(double Function(double x) f) => SampledCurveSeries(
      _f('unknown to plotter'),
      SampledCurve(
        [
          for (var i = 0; i <= 200; i++)
            if (i / 10 - 10 case final x)
              SampledPoint(x: x, y: f(x), valid: f(x).isFinite),
        ],
        const [0],
      ),
    );

    test('the points of the last frame are used', () {
      final view = fitSampled(frame([curve((x) => 100 * math.sin(x))]))!;
      expect((view.xMin, view.xMax), (-10, 10));
      expect(view.yMax, closeTo(120, 1));
    });

    test('a pole does not flatten the curve', () {
      final view = fitSampled(frame([curve((x) => 100 / x)]))!;
      expect(view.yMax, inInclusiveRange(50, 300));
    });

    test('nothing gives no view', () {
      expect(fitSampled(frame(const [])), isNull);
    });
  });

  test('a hidden series is not looked at', () {
    final view = fitSeries([
      DataSeries(
        data: const [Offset(0, 0), Offset(1000, 1000)],
        visible: false,
      ),
      DataSeries(data: const [Offset(0, 0), Offset(1, 1)]),
    ])!;
    expect(view.xMax, closeTo(1.1, 1e-9));
  });

  group('ViewportSpec', () {
    test('knows which bounds follow the series', () {
      const spec = ViewportSpec(xMin: 0, xMax: 5, yMin: 2);
      expect(spec.fitsX, isFalse);
      expect(spec.fitsYMin, isFalse);
      expect(spec.fitsYMax, isTrue);
      expect(spec.isFitted, isTrue);
      expect(spec.copyWith(yMax: 3).isFitted, isFalse);
      expect(const ViewportSpec.square(4).isFitted, isFalse);
    });

    test('has a usable range before the fit', () {
      expect(const ViewportSpec(xMin: 50).xMax, 70);
      expect(const ViewportSpec(yMax: -50).yMin, -70);
    });
  });
}
