// Torture tests for log-decade label formatting.

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  test('formatLogDecade stays total on extreme exponents', () {
    for (final exponent in [
      0,
      1,
      -1,
      308,
      -308,
      9223372036854775807,
      -9223372036854775808,
    ]) {
      expect(
        () => PlotNumberFormatter.formatLogDecade(exponent),
        returnsNormally,
        reason: 'exponent $exponent',
      );
      final label = PlotNumberFormatter.formatLogDecade(exponent);
      expect(label, isNotEmpty, reason: 'exponent $exponent');
    }
  });
}
