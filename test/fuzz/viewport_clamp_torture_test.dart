// Torture tests for viewport clamping with adversarial pan/zoom values.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  final random = math.Random(20261202);

  double coord() => switch (random.nextInt(7)) {
    0 => double.nan,
    1 => double.infinity,
    2 => double.negativeInfinity,
    3 => -0.0,
    4 => random.nextDouble() * 1e6 - 5e5,
    5 => 1e300,
    _ => 0,
  };

  test('clamp always returns finite pan and usable zoom', () {
    for (var i = 0; i < 600; i++) {
      final config = ResolvedConfig(
        viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -5, yMax: 5),
        interaction: PlotInteraction(
          unboundedPan: random.nextBool(),
          unboundedZoom: random.nextBool(),
        ),
        scale: ScaleSpec(
          xScale: random.nextBool() ? ScaleType.linear : ScaleType.logarithmic,
        ),
      );
      final viewport = PanZoom(
        zoom: 0.1 + random.nextDouble() * 10,
        panX: coord(),
        panY: coord(),
      );
      final clamped = PanZoom.clamp(viewport, config);
      expect(clamped.zoom.isFinite, isTrue, reason: 'zoom case $i');
      expect(clamped.zoom > 0, isTrue, reason: 'zoom case $i');
      expect(clamped.panX.isFinite, isTrue, reason: 'panX case $i');
      expect(clamped.panY.isFinite, isTrue, reason: 'panY case $i');
    }
  });
}
