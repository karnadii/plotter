import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/math/contour_levels.dart';

void main() {
  test('levels are round and leave out the outermost values', () {
    final values = [for (var i = 0; i <= 1000; i++) i / 1000];
    expect(contourLevelsFor([...values, 1e300, -1e300, double.nan]), [
      0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, //
    ]);
  });

  test('levels do not depend on the order of the values', () {
    final random = math.Random(3);
    for (var round = 0; round < 50; round++) {
      final values = [
        for (var i = 0; i < 1 + random.nextInt(400); i++)
          round.isEven ? random.nextInt(9) / 2 : math.exp(random.nextDouble()),
      ];
      final expected = contourLevelsFor([...values]..sort());
      expect(contourLevelsFor(values), expected);
      expect(contourLevelsFor([...values]..shuffle(random)), expected);
    }
  });

  test('a flat field has no levels', () {
    expect(contourLevelsFor(List.filled(100, 3)), isEmpty);
    expect(contourLevelsFor([double.nan]), isEmpty);
  });
}
