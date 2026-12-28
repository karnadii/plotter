// Least-squares regression series.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/series_renderers/regression_series_renderer.dart';
import 'package:plotter/src/sampling/regression_fit.dart';

void main() {
  group('RegressionSeries', () {
    test('linear fit recovers a straight line', () {
      final data = [for (var x = 0.0; x <= 10; x++) Offset(x, 2 * x + 3)];
      final fit = fitRegression(
        RegressionSeries(data: data, model: RegressionModel.linear),
      );
      expect(fit.fitted.length, 120);
      for (final p in fit.fitted) {
        expect((p.dy - (2 * p.dx + 3)).abs(), lessThan(1e-6));
      }
      expect(fit.samples, hasLength(data.length));
    });

    test('polynomial fit handles a quadratic', () {
      final data = [
        for (var x = -3.0; x <= 3; x += 0.5) Offset(x, x * x - 2 * x + 1),
      ];
      final fit = fitRegression(
        RegressionSeries(
          data: data,
          model: RegressionModel.polynomial,
          degree: 2,
        ),
      );
      for (final p in fit.fitted) {
        expect((p.dy - (p.dx * p.dx - 2 * p.dx + 1)).abs(), lessThan(1e-4));
      }
    });

    test('exponential fit ignores non-positive y', () {
      final data = [
        const Offset(0, 1),
        const Offset(1, 2.718281828),
        const Offset(2, 7.389056),
        const Offset(3, -5), // ignored
      ];
      final fit = fitRegression(
        RegressionSeries(data: data, model: RegressionModel.exponential),
      );
      expect(fit.samples, hasLength(3));
      expect(fit.samples.last.predicted, closeTo(7.389056, 0.01));
    });

    test('degenerate data falls back to a constant', () {
      final fit = fitRegression(
        RegressionSeries(data: const [Offset(1, 5), Offset(1, 5)]),
      );
      expect(fit.fitted, hasLength(2));
      expect(fit.fitted.first.dy, 5);
    });

    test('constructor validates inputs', () {
      expect(
        () => RegressionSeries(data: const [Offset(0, 0)]),
        throwsArgumentError,
      );
      expect(
        () => RegressionSeries(
          data: const [Offset(0, 0), Offset(1, 1)],
          degree: 0,
        ),
        throwsArgumentError,
      );
    });

    test('sampler, renderer and auto-fit wiring', () async {
      final series = RegressionSeries(
        data: const [Offset(0, 0), Offset(1, 1), Offset(2, 4)],
        showResiduals: true,
      );
      expect(
        PlotPainterUtils.rendererFor(series),
        isA<RegressionSeriesRenderer>(),
      );
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: -1, xMax: 3, yMin: -1, yMax: 5),
      );
      final sampler = SyncExpressionSampler(parser: MathParser());
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: config,
          panZoom: const PanZoom(),
          size: const Size(300, 200),
          revision: 1,
        ),
      );
      final sampled = frame.series.single as SampledRegressionSeries;
      expect(sampled.fitted.length, greaterThan(2));

      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(300, 200),
      );
      final recorder = PictureRecorder();
      PlotPainterUtils.rendererFor(series)!
          .render(Canvas(recorder), ctx, sampled, const Color(0xFF00FF00));
      expect(recorder.endRecording(), isNotNull);
    });
  });
}
