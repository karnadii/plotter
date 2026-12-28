// Torture tests for dash pattern handling in the paint helpers.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/rendering/drawing/path_utils.dart';

void main() {
  final random = math.Random(20261204);

  test('dash helpers are total on adversarial patterns', () {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(100, 50);
    for (var i = 0; i < 400; i++) {
      final pattern = List<double>.generate(
        random.nextInt(6),
        (_) => switch (random.nextInt(6)) {
          0 => double.nan,
          1 => double.infinity,
          2 => 0.0,
          3 => -1.0,
          4 => 1e300,
          _ => 1 + random.nextDouble() * 10,
        },
      );
      expect(
        () => dashPath(path, pattern),
        returnsNormally,
        reason: 'dashPath case $i: $pattern',
      );
      expect(
        () => dashedLineSegmentsPath([
          (start: Offset.zero, end: const Offset(100, 50)),
        ], pattern),
        returnsNormally,
        reason: 'dashedLineSegments case $i: $pattern',
      );
      expect(
        () => circularRingPath(const Offset(50, 50), 40, dashPattern: pattern),
        returnsNormally,
        reason: 'ring case $i: $pattern',
      );
    }
  });
}
