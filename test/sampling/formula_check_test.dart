import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

Future<PlotFrame> _frame(
  List<PlotSeries> series, [
  Map<String, double> parameters = const {},
]) => SyncExpressionSampler().sample(
  PlotSampleRequest(
    parameters: PlotParameters(parameters),
    spec: PlotSpec(series: series),
    config: ResolvedConfig(),
    panZoom: const PanZoom(),
    size: const Size(300, 300),
    revision: 1,
  ),
);

void main() {
  const bad = 'nope(x)';
  const point = PlotPoint('nope(1)', '0');
  final series = <String, PlotSeries>{
    'function': FunctionSeries(expression: bad),
    'function bound': FunctionSeries(expression: 'x', xMin: bad),
    'function domain': FunctionSeries(expression: 'x', domainPredicate: bad),
    'parametric': ParametricSeries(xExpression: 't', yExpression: bad),
    'polar': PolarSeries(rExpression: bad),
    'equation': ImplicitSeries(expression: 'y = $bad'),
    'heatmap': HeatmapSeries(expression: bad),
    'contour': ContourSeries(expression: bad),
    'vector field': VectorFieldSeries(dxExpression: '1', dyExpression: bad),
    'slope field': SlopeFieldSeries(expression: bad),
    'region': RegionBetweenSeries(upperExpression: bad, lowerExpression: '0'),
    'point': PointSeries(position: point),
    'segment': SegmentSeries(start: PlotPoint.zero, end: point),
    'circle': CircleSeries(center: PlotPoint.zero, radius: bad),
    'ellipse': EllipseSeries(
      center: PlotPoint.zero,
      radiusX: '2',
      radiusY: '1',
      rotation: bad,
    ),
    'conic': ConicSeries(a: '1', c: bad),
    'polygon': PolygonSeries(
      vertices: const [PlotPoint.zero, PlotPoint.at(1, 0), point],
    ),
    'Bézier curve': BezierSeries(
      points: const [PlotPoint.zero, PlotPoint.at(1, 0), point],
      degree: 2,
    ),
  };

  for (final MapEntry(key: name, value: broken) in series.entries) {
    test('a mistake in a $name is explained', () async {
      final frame = await _frame([broken]);
      expect(frame.diagnostic?.cause, PlotFrameFailureCause.expressionInvalid);
      expect(frame.diagnostic!.message, contains('no function "nope"'));
    });
  }

  group('a name without a value is explained', () {
    Future<String?> message(
      PlotSeries series, [
      Map<String, double> parameters = const {},
    ]) async => (await _frame([series], parameters)).diagnostic?.message;

    test('in a curve', () async {
      final curve = FunctionSeries(expression: 'a_1*sin(x)');
      expect(
        await message(curve),
        'Cannot plot "a_1*sin(x)": "a_1" has no value',
      );
      expect(await message(curve, {'a_1': 2}), isNull);
    });

    test('in a point', () async {
      final point = PointSeries(position: const PlotPoint('a', '2*a'));
      expect(await message(point), 'Cannot plot "a": "a" has no value');
      expect(await message(point, {'a': 2}), isNull);
    });

    test('and y has one only where the series covers the plane', () async {
      expect(
        await message(FunctionSeries(expression: 'x + y')),
        contains('"y" has no value'),
      );
      expect(await message(FunctionSeries(expression: 'x+y'), {'y': 1}), null);
      expect(await message(ImplicitSeries(expression: 'x = y^2')), isNull);
      expect(await message(HeatmapSeries(expression: 'x*y')), isNull);
      expect(await message(SlopeFieldSeries(expression: 'x-y')), isNull);
    });

    test('and one variable goes by one name', () async {
      for (final formula in ['x + t', 'cos(theta)*x', 'sin(x) + t']) {
        expect(
          await message(FunctionSeries(expression: formula)),
          contains('both stand for the variable of the curve'),
          reason: formula,
        );
      }
      final moving = FunctionSeries(expression: 'sin(x + t)');
      expect(await message(moving, {'t': 0.5}), isNull);
    });
  });

  test('the other series are still drawn', () async {
    final frame = await _frame([
      HeatmapSeries(expression: bad),
      FunctionSeries(expression: 'x'),
    ]);
    expect(frame.status, PlotSampleStatus.partial);
  });

  test('a hidden series is not checked', () async {
    final frame = await _frame([
      FunctionSeries(expression: bad, visible: false),
      FunctionSeries(expression: 'x'),
    ]);
    expect(frame.diagnostic, isNull);
  });
}
