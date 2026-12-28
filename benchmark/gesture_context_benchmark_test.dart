import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;

/// Measures how long it takes to create a [PlotRenderContext], at the rate of
/// pointer events: about 60 per second for hovering and 120 for pinching.
///
/// Each has to stay a small part of a frame.
void main() {
  // Pinch path uses a non-default zoom + non-zero pan; hover path
  // uses the default viewport. Both must be exercised so the bench
  // covers the cases that trigger `PlotRenderContext`.
  group('PlotRenderContext at gesture rate', () {
    test('hover-rate calls (60 Hz, 10s)', () {
      const canvasSize = Size(1200, 800);
      const viewport = vp.ViewportSpec(
        xMin: -5,
        xMax: 5,
        yMin: -5,
        yMax: 5,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const viewportPos = PanZoom();

      // Warmup — first call pays JIT / closure-inlining cost.
      for (var i = 0; i < 100; i++) {
        PlotRenderContext(config, viewportPos, canvasSize);
      }

      // 600 calls ≈ 10 s at 60 Hz. Sustained hover over a long
      // session is the worst case.
      const iterations = 600;
      final sw = Stopwatch()..start();
      for (var i = 0; i < iterations; i++) {
        PlotRenderContext(config, viewportPos, canvasSize);
      }
      sw.stop();

      final perCallUs = sw.elapsedMicroseconds / iterations;
      final totalMs = sw.elapsedMicroseconds / 1000.0;
      // Frame budget at 60 Hz = 16.67 ms. The full frame is shared
      // with sampling, painting, and the rest of the pipeline;
      // gesture work needs to be a tiny slice, well under 1 ms.
      const gestureBudgetMs = 1.0;

      // ignore: avoid_print
      print(
        'hover-rate ctx: '
        '${perCallUs.toStringAsFixed(2)} µs/call '
        '($iterations iters, ${totalMs.toStringAsFixed(1)} ms total) '
        '— ${perCallUs / 1000.0 < gestureBudgetMs ? "under" : "OVER"} '
        'the 1 ms gesture budget per call.',
      );

      expect(perCallUs / 1000.0, lessThan(gestureBudgetMs));
    });

    test('pinch-rate calls (120 Hz, 10s)', () {
      // Pinch runs hotter than hover, with TWO allocations per tick
      // on the drag path. 1200 calls ≈
      // 10 s of sustained pinch.
      const canvasSize = Size(1200, 800);
      const viewport = vp.ViewportSpec(
        xMin: -5,
        xMax: 5,
        yMin: -5,
        yMax: 5,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const viewportPos = PanZoom(zoom: 2.5, panX: 1.0, panY: -1.0);

      // Warmup.
      for (var i = 0; i < 100; i++) {
        PlotRenderContext(config, viewportPos, canvasSize);
      }

      const iterations = 1200;
      final sw = Stopwatch()..start();
      for (var i = 0; i < iterations; i++) {
        PlotRenderContext(config, viewportPos, canvasSize);
      }
      sw.stop();

      final perCallUs = sw.elapsedMicroseconds / iterations;
      final totalMs = sw.elapsedMicroseconds / 1000.0;
      const gestureBudgetMs = 1.0;

      // ignore: avoid_print
      print(
        'pinch-rate ctx: '
        '${perCallUs.toStringAsFixed(2)} µs/call '
        '($iterations iters, ${totalMs.toStringAsFixed(1)} ms total) '
        '— ${perCallUs / 1000.0 < gestureBudgetMs ? "under" : "OVER"} '
        'the 1 ms gesture budget per call.',
      );

      expect(perCallUs / 1000.0, lessThan(gestureBudgetMs));
    });
  });
}
