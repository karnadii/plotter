// Chrome passes are resolved through the per-plot PlotRenderers.

import 'dart:ui' show Canvas;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/plot_renderers_lookup.dart';

class _StubRenderer extends ChromeRenderer {
  const _StubRenderer();
  @override
  void render(Canvas canvas, PlotRenderContext context) {}
}

void main() {
  test('an empty PlotRenderers provides the three built-in passes', () {
    const renderers = PlotRenderers.empty();
    expect(renderers.chromeFor(ChromeLayer.grid), isA<GridChromeRenderer>());
    expect(renderers.chromeFor(ChromeLayer.axes), isA<AxisChromeRenderer>());
    expect(renderers.chromeFor(ChromeLayer.labels), isA<LabelChromeRenderer>());
  });

  test('withChrome replaces a pass without touching others', () {
    const stub = _StubRenderer();
    final renderers = const PlotRenderers.empty().withChrome(
      ChromeLayer.grid,
      stub,
    );
    expect(renderers.chromeFor(ChromeLayer.grid), stub);
    expect(renderers.chromeFor(ChromeLayer.axes), isA<AxisChromeRenderer>());
  });

  test('the chrome map takes part in equality, so a swap repaints', () {
    const stub = _StubRenderer();
    final a = const PlotRenderers.empty().withChrome(ChromeLayer.grid, stub);
    final b = const PlotRenderers.empty().withChrome(ChromeLayer.grid, stub);
    expect(a, b);
    expect(a, isNot(const PlotRenderers.empty()));
  });

  test('every ChromeLayer value resolves to a pass', () {
    const renderers = PlotRenderers.empty();
    for (final layer in ChromeLayer.values) {
      expect(renderers.chromeFor(layer), isA<ChromeRenderer>());
    }
  });
}
