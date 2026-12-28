// Torture tests for opacity application across renderers.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/constants.dart';

void main() {
  test('applyOpacity is total on adversarial values', () {
    for (final opacity in [
      0.0,
      1.0,
      -1.0,
      2.0,
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      expect(
        () => PlotConstants.applyOpacity(const Color(0xFF336699), opacity),
        returnsNormally,
        reason: 'opacity $opacity',
      );
    }
  });
}
