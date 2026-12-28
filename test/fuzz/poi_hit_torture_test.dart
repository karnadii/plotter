// Torture tests for POI hit testing with adversarial radii.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

void main() {
  final random = math.Random(20261208);

  test('findPoiHit stays total on adversarial radii', () {
    final frame = PlotFrame(revision: 0, series: const []);
    final config = ResolvedConfig();
    for (var i = 0; i < 500; i++) {
      final radius = switch (random.nextInt(6)) {
        0 => double.nan,
        1 => double.infinity,
        2 => -1.0,
        3 => 0.0,
        4 => 1e300,
        _ => random.nextDouble() * 50,
      };
      final position = Offset(
        random.nextDouble() * 400,
        random.nextDouble() * 300,
      );
      expect(
        () => PlotPainterUtils.findPoiHit(
          position,
          const ui.Size(400, 300),
          frame,
          config,
          const PanZoom(),
          maxRadius: radius,
        ),
        returnsNormally,
        reason: 'case $i: $radius',
      );
    }
  });
}
