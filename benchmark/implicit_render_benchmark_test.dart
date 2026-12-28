import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/series_renderers/implicit_series_renderer.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Measures contour and fill rendering for an implicit curve on a dense grid.
void main() {
  test('ImplicitSeriesRenderer at 300x300 grid (per-frame budget)', () {
    final parser = MathParser();
    const canvasSize = Size(1200, 1200);
    const viewport = vp.ViewportSpec(
      xMin: -5,
      xMax: 5,
      yMin: -5,
      yMax: 5,
      lockAspectRatio: false,
    );
    final config = ResolvedConfig().copyWith(viewport: viewport);
    final ctx = PlotRenderContext(config, const PanZoom(), canvasSize);

    // x^2 + y^2 = 25 — a circle that exercises all marching-squares
    // cases (0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15)
    // at the boundary instead of clustering them on the corners.
    final series = ImplicitSeries(expression: 'x^2 + y^2 = 25');
    final sampled = CurveSampling.sampleImplicit(
      ctx,
      series,
      parser,
      PlotParameters.empty,
      holder: CurveCacheHolder(),
    );
    expect(sampled.grid.columns, 300);
    expect(sampled.grid.rows, 300);

    final renderer = ImplicitSeriesRenderer();
    const color = Color(0xFF000000);
    const iterations = 50;

    // Warmup — first paint pays JIT / cache cost.
    for (var i = 0; i < 5; i++) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      renderer.render(canvas, ctx, sampled, color);
      recorder.endRecording().dispose();
    }

    final sw = Stopwatch()..start();
    for (var i = 0; i < iterations; i++) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      renderer.render(canvas, ctx, sampled, color);
      recorder.endRecording().dispose();
    }
    sw.stop();

    final perFrameMs = sw.elapsedMicroseconds / iterations / 1000.0;
    // 16ms = one 60Hz frame. The threshold to revisit is if profiling
    // shows the inner loop hot." A single implicit render eating a
    // full frame on its own is "hot"; well under that, it's not.
    const hotThresholdMs = 16.0;

    // ignore: avoid_print
    print(
      '[B10 bench] implicit render at 300x300 grid: '
      '$perFrameMs ms/frame over $iterations iters '
      '(${sw.elapsedMilliseconds} ms total) '
      '— ${hotThresholdMs - perFrameMs > 0 ? "under" : "OVER"} '
      'the 16ms hot threshold.',
    );

    expect(perFrameMs, lessThan(hotThresholdMs));
  });
}
