import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

/// Regression: when the user pans past the clamp limit, the sampler
/// and renderer must agree on the visible viewport. Otherwise the
/// sampled cells fall outside dataRect, the heatmap vanishes, and
/// the cartesian grid shows through on the un-painted area.
void main() {
  testWidgets('heatmap covers dataRect when pan exceeds clamp', (tester) async {
    const size = Size(400, 600);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: size.width,
            height: size.height,
            child: Plot(
              spec: PlotSpec(
                series: [
                  HeatmapSeries(
                    expression: '1',
                    resolution: 30,
                    minZ: 0,
                    maxZ: 1,
                    colors: const [Colors.red, Colors.red],
                  ),
                ],
              ),
              viewport: const ViewportSpec(
                xMin: -5,
                xMax: 5,
                yMin: -5,
                yMax: 5,
                lockAspectRatio: false,
              ),
              // 25 is past the ±1.5× range clamp (±15).
              initialPanZoom: PanZoom(panY: 25.0),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final image = await _capturePlot(tester);
    addTearDown(image.dispose);
    final byteData = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final bytes = byteData!.buffer.asUint8List();
    final width = image.width;

    // Every row sampled at x=200 should be red (244, 67, 54) — the
    // heatmap fills the canvas, no grid showing through.
    for (final y in [0, 100, 300, 500, 595, 599]) {
      final i = (y * width + 200) * 4;
      final r = bytes[i];
      final g = bytes[i + 1];
      final b = bytes[i + 2];
      expect(r, greaterThan(200), reason: 'y=$y: r=$r (expected heatmap)');
      expect(g, lessThan(100), reason: 'y=$y: g=$g');
      expect(b, lessThan(100), reason: 'y=$y: b=$b');
    }
  });

  testWidgets(
    'heatmap covers dataRect with lockAspectRatio: true and normal pan',
    (tester) async {
      const size = Size(400, 600);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: size.width,
              height: size.height,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    HeatmapSeries(
                      expression: '1',
                      resolution: 30,
                      minZ: 0,
                      maxZ: 1,
                      colors: const [Colors.red, Colors.red],
                    ),
                  ],
                ),
                viewport: const ViewportSpec(
                  xMin: -5,
                  xMax: 5,
                  yMin: -5,
                  yMax: 5,
                  lockAspectRatio: true,
                ),
                initialPanZoom: PanZoom(panY: 3.0),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final image = await _capturePlot(tester);
      addTearDown(image.dispose);
      final byteData = await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      final bytes = byteData!.buffer.asUint8List();
      final width = image.width;

      // Every row sampled at x=200 should be red (244, 67, 54)
      for (final y in [0, 100, 300, 500, 595, 599]) {
        final i = (y * width + 200) * 4;
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        expect(r, greaterThan(200), reason: 'y=$y: r=$r (expected heatmap)');
        expect(g, lessThan(100), reason: 'y=$y: g=$g');
        expect(b, lessThan(100), reason: 'y=$y: b=$b');
      }
    },
  );

  testWidgets('heatmap covers dataRect when dragged dynamically (normal pan)', (
    tester,
  ) async {
    const size = Size(400, 600);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: size.width,
            height: size.height,
            child: Plot(
              spec: PlotSpec(
                series: [
                  HeatmapSeries(
                    expression: '1',
                    resolution: 30,
                    minZ: 0,
                    maxZ: 1,
                    colors: const [Colors.red, Colors.red],
                  ),
                ],
              ),
              viewport: const ViewportSpec(
                xMin: -5,
                xMax: 5,
                yMin: -5,
                yMax: 5,
                lockAspectRatio: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final plotFinder = find.byType(Plot);
    final center = tester.getCenter(plotFinder);

    // Drag the plot vertically (to simulate panning)
    await tester.dragFrom(center, const Offset(0, -100));
    await tester.pumpAndSettle();

    final image = await _capturePlot(tester);
    addTearDown(image.dispose);
    final byteData = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final bytes = byteData!.buffer.asUint8List();
    final width = image.width;

    // Every row sampled at x=200 should be red (244, 67, 54)
    for (final y in [0, 100, 300, 500, 595, 599]) {
      final i = (y * width + 200) * 4;
      final r = bytes[i];
      final g = bytes[i + 1];
      final b = bytes[i + 2];
      expect(r, greaterThan(200), reason: 'y=$y: r=$r (expected heatmap)');
      expect(g, lessThan(100), reason: 'y=$y: g=$g');
      expect(b, lessThan(100), reason: 'y=$y: b=$b');
    }
  });
}

Future<ui.Image> _capturePlot(WidgetTester tester) async {
  // The series layer lives in its own RepaintBoundary next to the chrome
  // and overlay layers; find it by its painter rather than by index.
  final repaintBoundary = tester.renderObject<RenderRepaintBoundary>(
    find
        .ancestor(
          of: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is StaticPlotPainter,
          ),
          matching: find.byType(RepaintBoundary),
        )
        .first,
  );
  final image = await tester.runAsync(
    () => repaintBoundary.toImage(pixelRatio: 1.0),
  );
  return image!;
}
