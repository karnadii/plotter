// Torture tests for small numeric helpers used across the paint path.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/constants.dart';

void main() {
  final random = math.Random(20261203);

  double num() => switch (random.nextInt(7)) {
    0 => double.nan,
    1 => double.infinity,
    2 => double.negativeInfinity,
    3 => -0.0,
    4 => random.nextDouble() * 2000,
    5 => 1e300,
    _ => double.minPositive,
  };

  test('responsiveFontSize stays total on adversarial rects', () {
    for (var i = 0; i < 500; i++) {
      final rect = ui.Rect.fromLTWH(num(), num(), num(), num());
      final size = PlotConstants.responsiveFontSize(rect, num());
      expect(size.isNaN || size >= 0, isTrue, reason: 'case $i: $size');
    }
  });
}
