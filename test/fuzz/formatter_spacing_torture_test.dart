// Torture tests for tick formatting and spacing resolution with adversarial
// magnitudes. Deterministic seed.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/grid_spacing_calculator.dart';

void main() {
  final random = math.Random(20261129);

  double value() => switch (random.nextInt(8)) {
    0 => double.nan,
    1 => double.infinity,
    2 => double.negativeInfinity,
    3 => -0.0,
    4 => random.nextDouble() * 1e6 - 5e5,
    5 => math.pow(10, -300 + random.nextInt(600)).toDouble(),
    6 => math.pi / random.nextInt(13 + 1).clamp(1, 13),
    _ => double.maxFinite,
  };

  test('formatPi is total and returns finite or null labels', () {
    for (var i = 0; i < 800; i++) {
      final v = value();
      final spacing = random.nextBool() ? value() : math.pi / 2;
      final label = PlotNumberFormatter.formatPi(v, spacing);
      if (label != null) {
        expect(label, isNotEmpty, reason: 'case $i');
        expect(label, isNot(contains('null')), reason: 'case $i');
      }
    }
  });

  test('spacing calculators stay total on adversarial ranges', () {
    for (var i = 0; i < 500; i++) {
      final range = value();
      final pixels = random.nextBool() ? value() : 400.0;
      final spacing = GridSpacingCalculator.calculateOptimalSpacing(
        range,
        pixelLength: pixels,
      );
      expect(
        spacing.isNaN || spacing == 1.0 || spacing > 0,
        isTrue,
        reason: 'case $i: $range / $pixels -> $spacing',
      );
      final minor = GridSpacingCalculator.calculateMinorSubdivisions(spacing);
      expect(minor, greaterThan(0), reason: 'case $i');
    }
  });
}
