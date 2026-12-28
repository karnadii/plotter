// Torture tests for palette resolution.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  test('resolved palettes stay bounded and stable', () {
    for (final palette in [
      null,
      <Color>[],
      const [Colors.red],
      List<Color>.generate(20, (i) => Color(i)),
    ]) {
      final config = ResolvedConfig(theme: PlotTheme(seriesColors: palette));
      for (final count in [-5, 0, 1, 3, 37]) {
        final colors = config.resolveSeriesColors(count);
        expect(colors.length, count < 0 ? 0 : count);
        expect(config.resolveSeriesColors(count), colors);
      }
    }
  });
}
