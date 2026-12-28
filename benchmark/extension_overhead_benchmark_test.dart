// Cycle B — overhead of the modularity indirection (per-plot renderer
// resolution and chrome pass registry). Timings are reported; assertions pin
// correctness so the benchmark cannot silently stop doing work.

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/plot_renderers_lookup.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';

final class _BenchChromeRenderer extends GridChromeRenderer {
  const _BenchChromeRenderer() : super();
  @override
  void render(ui.Canvas canvas, PlotRenderContext context) {}
}

void main() {
  group('extension overhead benchmarks', () {
    test('chrome pass registry — 60 frames default vs override', () {
      const size = ui.Size(640, 480);
      final config = ResolvedConfig(theme: PlotTheme.light());
      final overridden = config.copyWith(
        renderers: PlotRenderers(
          chrome: {ChromeLayer.grid: const _BenchChromeRenderer()},
        ),
      );

      double paintMs(ResolvedConfig cfg) {
        // Warm up.
        for (var i = 0; i < 3; i++) {
          final recorder = ui.PictureRecorder();
          ChromePlotPainter(config: cfg).paint(ui.Canvas(recorder), size);
          recorder.endRecording();
        }
        final sw = Stopwatch()..start();
        for (var i = 0; i < 60; i++) {
          final recorder = ui.PictureRecorder();
          ChromePlotPainter(config: cfg).paint(ui.Canvas(recorder), size);
          expect(recorder.endRecording(), isNotNull);
        }
        sw.stop();
        return sw.elapsedMicroseconds / 60 / 1000;
      }

      final base = paintMs(config);
      final withOverride = paintMs(overridden);
      debugPrint(
        'BENCH chrome 60 frames: default ${base.toStringAsFixed(3)} ms/frame, '
        'override ${withOverride.toStringAsFixed(3)} ms/frame',
      );
      expect(base, greaterThan(0));
      expect(withOverride, greaterThan(0));
    });

    test('per-plot renderer lookup — 100k resolutions', () {
      final series = FunctionSeries(expression: 'x');
      final direct = SeriesRendererRegistry.rendererFor(series);
      final perPlot = const PlotRenderers.empty();
      final sw = Stopwatch()..start();
      var hits = 0;
      for (var i = 0; i < 100000; i++) {
        if (perPlot.rendererFor(series) != null) hits++;
      }
      sw.stop();
      debugPrint(
        'BENCH renderer lookup 100k: ${sw.elapsedMilliseconds} ms '
        '(${(sw.elapsedMicroseconds / 100000).toStringAsFixed(3)} us/lookup)',
      );
      expect(direct, isNotNull);
      expect(hits, 100000);
    });
  });
}
