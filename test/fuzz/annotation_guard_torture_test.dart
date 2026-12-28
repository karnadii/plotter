// Torture tests for the public annotation paint guards.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  final random = math.Random(20261207);

  double coord() => switch (random.nextInt(6)) {
    0 => double.nan,
    1 => double.infinity,
    2 => 0.0,
    3 => -1.0,
    4 => random.nextDouble() * 100,
    _ => 1e300,
  };

  test('isPlottable and claimRect stay total', () {
    for (var i = 0; i < 600; i++) {
      final scale = ScaleSpec(
        xScale: random.nextBool() ? ScaleType.linear : ScaleType.logarithmic,
        yScale: random.nextBool() ? ScaleType.linear : ScaleType.logarithmic,
      );
      expect(
        () => AnnotationPaintGuards.isPlottable(coord(), coord(), scale),
        returnsNormally,
        reason: 'case $i',
      );
      final candidate = ui.Rect.fromLTWH(coord(), coord(), coord(), coord());
      expect(
        () => AnnotationPaintGuards.claimRect(
          <ui.Rect>[candidate],
          candidate,
          coord(),
        ),
        returnsNormally,
        reason: 'case $i',
      );
    }
  });
}
