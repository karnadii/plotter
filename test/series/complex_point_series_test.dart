// Complex points on the (re, im) plane.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/series_renderers/complex_point_series_renderer.dart';

void main() {
  group('ComplexPointSeries', () {
    test('maps expression pairs to plane coordinates', () async {
      final series = ComplexPointSeries.family(
        realExpressions: const ['a', 'cos(0)'],
        imaginaryExpressions: const ['b', 'sin(0)'],
      );
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
      );
      final sampler = SyncExpressionSampler(parser: MathParser());
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: config,
          panZoom: const PanZoom(),
          size: const Size(200, 200),
          revision: 1,
          parameters: const PlotParameters({'a': 1.5, 'b': -0.5}),
        ),
      );
      final sampled = frame.series.single as SampledComplexPointSeries;
      expect(sampled.points, hasLength(2));
      expect(sampled.points.first.dx, closeTo(1.5, 1e-9));
      expect(sampled.points.first.dy, closeTo(-0.5, 1e-9));
      expect(sampled.points.last.dx, closeTo(1, 1e-9));
    });

    test('validates expression lists', () {
      expect(
        () => ComplexPointSeries.family(
          realExpressions: const ['1', '2'],
          imaginaryExpressions: const ['3'],
        ),
        throwsArgumentError,
      );
      expect(
        () => ComplexPointSeries(realExpression: '1', imaginaryExpression: '2'),
        returnsNormally,
      );
    });

    test('renderer is registered and renders', () {
      final series = ComplexPointSeries(
        realExpression: '1',
        imaginaryExpression: '2',
      );
      expect(
        PlotPainterUtils.rendererFor(series),
        isA<ComplexPointSeriesRenderer>(),
      );
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
      );
      const size = Size(200, 200);
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final recorder = PictureRecorder();
      PlotPainterUtils.rendererFor(series)!.render(
        Canvas(recorder),
        ctx,
        SampledComplexPointSeries(series, const [Offset(1, 2)]),
        const Color(0xFF00FF00),
      );
      expect(recorder.endRecording(), isNotNull);
    });
  });
}
