import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('PlotTheme.resolve', () {
    final light = PlotTheme.light();
    final dark = PlotTheme.dark();

    test('returns light under Brightness.light', () {
      final resolved = PlotTheme.resolve(
        light: light,
        dark: dark,
        brightness: Brightness.light,
      );
      expect(resolved, same(light));
    });

    test('returns dark under Brightness.dark', () {
      final resolved = PlotTheme.resolve(
        light: light,
        dark: dark,
        brightness: Brightness.dark,
      );
      expect(resolved, same(dark));
    });

    test('returns the same instance passed in (no copy / no factory call)', () {
      final customLight = PlotTheme.light().copyWith(
        backgroundColor: const Color(0xFF112233),
      );
      final resolved = PlotTheme.resolve(
        light: customLight,
        dark: dark,
        brightness: Brightness.light,
      );
      expect(identical(resolved, customLight), isTrue);
    });
  });
}
