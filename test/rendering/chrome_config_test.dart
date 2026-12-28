import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

const _customEngine = PlotChromeConfig(
  opacity: OpacityLayers.opaque,
  targetPixelGap: 120,
  smallCanvasGap: 120,
);

void main() {
  group('canonical chrome engine', () {
    test('ResolvedConfig defaults to the standard engine', () {
      final config = ResolvedConfig();
      expect(config.chromeConfig, PlotChromeConfig.standard);
      expect(config.chromeConfig.opacity, OpacityLayers.standard);
    });

    test('custom opaque engine overrides work explicitly', () {
      final config = ResolvedConfig(chromeConfig: _customEngine);
      expect(config.chromeConfig, _customEngine);
      expect(config.chromeConfig.opacity, OpacityLayers.opaque);
    });

    test('copyWith preserves the engine in both directions', () {
      final standard = ResolvedConfig();
      final custom = standard.copyWith(chromeConfig: _customEngine);
      expect(custom.chromeConfig, _customEngine);
      final backToStandard = custom.copyWith(
        chromeConfig: PlotChromeConfig.standard,
      );
      expect(backToStandard.chromeConfig, PlotChromeConfig.standard);
      expect(
        standard.copyWith(adaptGridToBackground: false).chromeConfig,
        PlotChromeConfig.standard,
      );
    });

    test('Plot and StaticPlot resolve to the standard engine', () {
      const spec = PlotSpec(series: []);
      final plot = Plot(spec: spec);
      final staticPlot = StaticPlot(spec: spec);
      expect(plot.chromeConfig, PlotChromeConfig.standard);
      expect(staticPlot.chromeConfig, PlotChromeConfig.standard);
    });
  });
}
