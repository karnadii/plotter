// A regression corpus for finite inputs whose quotient overflows to
// infinity before an integer conversion. Deterministic, no randomness needed.

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/core/math/parametric_polar_sampler_kernel.dart';

void main() {
  group('overflowing finite quotients', () {
    test('interactiveParametricGrid stays total on huge domains', () {
      expect(
        () => interactiveParametricGrid(-1e308, 1e308, 100),
        returnsNormally,
      );
      expect(() => interactiveParametricGrid(0, 1e308, 100), returnsNormally);
    });

    test('axis label pass survives an overflowing tick quotient', () {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -1e308,
          xMax: 1e308,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        xAxis: const AxisStyle(step: 1e-308),
      );
      final recorder = ui.PictureRecorder();
      expect(
        () => StaticPlotPainter(
          frame: PlotFrame(revision: 0, series: const []),
          config: config,
          panZoom: const PanZoom(),
        ).paint(ui.Canvas(recorder), const ui.Size(400, 300)),
        returnsNormally,
      );
      recorder.endRecording();
    });
  });
}
