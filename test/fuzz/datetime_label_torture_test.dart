// Torture tests for date-time tick label formatting.

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/axes/tick_label_format.dart';

void main() {
  test('date-time labels stay total on extreme finite values', () {
    const values = [
      0.0,
      -1.0,
      1e12,
      1e15,
      1e18,
      1e30,
      1e300,
      -1e300,
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ];
    for (final value in values) {
      for (final spacing in [1.0, 86400000.0, 31536000000.0, 1e300]) {
        expect(
          () => formatTickValue(value, spacing, AxisType.dateTime),
          returnsNormally,
          reason: '$value / $spacing',
        );
      }
    }
  });
}
