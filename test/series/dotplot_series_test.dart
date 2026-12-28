// First-class dot plot series.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/series_renderers/dotplot_series_renderer.dart';

void main() {
  group('DotPlotSeries', () {
    test('fromValues bins and stacks dots', () {
      final series = DotPlotSeries.fromValues(
        [0.1, 0.15, 0.9, 0.92, 0.93],
        min: 0,
        max: 1,
        binCount: 2,
      );
      expect(series.dots, hasLength(5));
      final low = series.dots.where((d) => d.value < 0.5).toList();
      final high = series.dots.where((d) => d.value > 0.5).toList();
      expect(low, hasLength(2));
      expect(high, hasLength(3));
      expect(low.map((d) => d.stack), orderedEquals([0, 1]));
      expect(high.map((d) => d.stack), orderedEquals([0, 1, 2]));
    });

    test('non-finite values are ignored and bounds are validated', () {
      final series = DotPlotSeries.fromValues(
        [double.nan, 0.5, double.infinity],
        min: 0,
        max: 1,
        binCount: 4,
      );
      expect(series.dots, hasLength(1));
      expect(
        () => DotPlotSeries.fromValues([], min: 2, max: 1),
        throwsArgumentError,
      );
      expect(
        () => DotPlotSeries.fromValues([], min: 0, max: 1, binCount: 0),
        throwsArgumentError,
      );
    });

    test('copyWith keeps identity fields', () {
      final series = DotPlotSeries(
        dots: const [DotPlotItem(value: 1, stack: 0)],
        radius: 4,
      );
      expect(series.copyWith().radius, 4);
      expect(series.copyWith(clearRadius: true).radius, isNull);
      expect(series.dots, isNotEmpty);
      expect(series.props.length, greaterThan(3));
    });

    test('sampler passes dots through and a renderer is registered', () async {
      final series = DotPlotSeries(
        dots: const [DotPlotItem(value: 0.5, stack: 0)],
      );
      expect(
        PlotPainterUtils.rendererFor(series),
        isA<DotPlotSeriesRenderer>(),
      );

      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final sampler = SyncExpressionSampler(parser: MathParser());
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: config,
          panZoom: const PanZoom(),
          size: const Size(200, 200),
          revision: 1,
        ),
      );
      final sampled = frame.series.single as SampledDotPlotSeries;
      expect(sampled.dots, hasLength(1));
    });

    test('a dot plot renders without throwing', () {
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      const size = Size(200, 200);
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final series = DotPlotSeries.fromValues(
        [0.1, 0.2, 0.5, 0.5],
        min: 0,
        max: 1,
        binCount: 5,
      );
      final recorder = PictureRecorder();
      PlotPainterUtils.rendererFor(series)!.render(
        Canvas(recorder),
        ctx,
        SampledDotPlotSeries(series, series.dots),
        const Color(0xFF00FF00),
      );
      expect(recorder.endRecording(), isNotNull);
    });
  });
}
