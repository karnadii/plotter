// Engine wiring: the standard engine controls grid spacing, opacity, and projection.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/grid/grid_renderer.dart';

const _coarseEngine = PlotChromeConfig(
  opacity: OpacityLayers.opaque,
  targetPixelGap: 120,
  smallCanvasGap: 120,
);

void main() {
  test('standard engine changes major spacing vs custom 120px engine', () {
    const viewport = ViewportSpec(xMin: -50, xMax: 50, yMin: -50, yMax: 50);
    const size = Size(800, 800);

    final coarse = PlotRenderContext(
      ResolvedConfig(viewport: viewport, chromeConfig: _coarseEngine),
      const PanZoom(),
      size,
    );
    final standard = PlotRenderContext(
      ResolvedConfig(viewport: viewport),
      const PanZoom(),
      size,
    );

    expect(coarse.xGridSpacing, 20);
    expect(standard.xGridSpacing, 10);
    expect(standard.config.chromeConfig, PlotChromeConfig.standard);
  });

  test('a small plot has lines closer together, so it still shows numbers', () {
    double spacing(double side) => PlotRenderContext(
      ResolvedConfig(viewport: const ViewportSpec.square(6)),
      const PanZoom(),
      Size.square(side),
    ).xGridSpacing;
    // At least 80 pixels between two numbers, or 56 on a small plot.
    expect(spacing(420), 5);
    expect(spacing(380), 2);
  });

  test('explicit axis step still overrides the engine', () {
    final ctx = PlotRenderContext(
      ResolvedConfig(
        viewport: ViewportSpec(xMin: -50, xMax: 50, yMin: -50, yMax: 50),
        xAxis: AxisStyle(step: 7),
        chromeConfig: PlotChromeConfig.standard,
      ),
      const PanZoom(),
      const Size(800, 800),
    );
    expect(ctx.xGridSpacing, 7);
  });

  test('engine unifies steps on aspect-locked non-square canvases', () {
    final ctx = PlotRenderContext(
      ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -15,
          xMax: 15,
          yMin: -8,
          yMax: 8,
          lockAspectRatio: true,
        ),
        chromeConfig: PlotChromeConfig.standard,
      ),
      const PanZoom(),
      const Size(800, 300),
    );
    expect(ctx.xGridSpacing, ctx.yGridSpacing);
  });

  test('engine polar labels never throw on a tiny canvas', () async {
    final config = ResolvedConfig(
      viewport: const ViewportSpec(xMin: -5, xMax: 5, yMin: -5, yMax: 5),
      grid: const PolarGrid(),
      chromeConfig: PlotChromeConfig.standard,
    );
    const size = Size(60, 40);
    final ctx = PlotRenderContext(config, const PanZoom(), size);
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    GridRenderer.drawGrid(canvas, ctx);
    GridRenderer.drawPolarAngleLabels(canvas, ctx);
    final image = await recorder.endRecording().toImage(60, 40);
    addTearDown(image.dispose);
  });

  test('custom 120px engine keeps the coarse spacing density', () {
    final ctx = PlotRenderContext(
      ResolvedConfig(
        viewport: ViewportSpec(xMin: -50, xMax: 50, yMin: -50, yMax: 50),
        chromeConfig: _coarseEngine,
      ),
      const PanZoom(),
      const Size(800, 800),
    );
    expect(ctx.xGridSpacing, 20);
  });
}
