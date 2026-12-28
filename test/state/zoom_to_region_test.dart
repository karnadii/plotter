// PlotController.zoomToRegion and the shared ViewportManager.positionForRegion
// that the rectangle-zoom gesture now also uses.

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/viewport_manager.dart';

void main() {
  group('positionForRegion', () {
    test('corners in any order give the same position', () {
      final manager = ViewportManager(
        config: ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
          ),
        ),
      );
      addTearDown(manager.dispose);
      const size = ui.Size(400, 400);
      final a = manager.positionForRegion(
        xMin: 1,
        xMax: 3,
        yMin: -2,
        yMax: 4,
        canvasSize: size,
      );
      final b = manager.positionForRegion(
        xMin: 3,
        xMax: 1,
        yMin: 4,
        yMax: -2,
        canvasSize: size,
      );
      expect(b, a);
    });
  });

  group('PlotController.zoomToRegion', () {
    Future<PlotController> mount(WidgetTester tester) async {
      tester.view.physicalSize = const ui.Size(400, 400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = PlotController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              viewport: const ViewportSpec(
                xMin: -10,
                xMax: 10,
                yMin: -10,
                yMax: 10,
              ),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    testWidgets('shows the region fully and centred', (tester) async {
      final c = await mount(tester);
      c.zoomToRegion(xMin: 2, xMax: 6, yMin: -1, yMax: 3, animate: false);
      await tester.pump();

      final b = c.renderedBounds;
      expect(b.xMin, lessThanOrEqualTo(2 + 1e-9));
      expect(b.xMax, greaterThanOrEqualTo(6 - 1e-9));
      expect(b.yMin, lessThanOrEqualTo(-1 + 1e-9));
      expect(b.yMax, greaterThanOrEqualTo(3 - 1e-9));
      expect((b.xMin + b.xMax) / 2, closeTo(4, 1e-6));
      expect((b.yMin + b.yMax) / 2, closeTo(1, 1e-6));
    });

    testWidgets('a wide region is fitted by its larger extent, not stretched', (
      tester,
    ) async {
      final c = await mount(tester);
      c.zoomToRegion(xMin: -4, xMax: 4, yMin: -1, yMax: 1, animate: false);
      await tester.pump();
      final b = c.renderedBounds;
      // x is the binding axis: exactly the requested width, y has margin.
      expect(b.xMax - b.xMin, closeTo(8, 1e-6));
      expect(b.yMax - b.yMin, greaterThan(2));
    });

    testWidgets('animates, ends at the same place, and is undoable', (
      tester,
    ) async {
      final c = await mount(tester);
      final instant = PanZoom(
        zoom: c.panZoom.zoom,
        panX: c.panZoom.panX,
        panY: c.panZoom.panY,
      );
      c.zoomToRegion(xMin: 2, xMax: 6, yMin: -1, yMax: 3);
      await tester.pumpAndSettle();
      final animatedEnd = c.panZoom;
      expect(animatedEnd, isNot(instant));
      expect(c.canUndo, isTrue, reason: 'an animated move is recorded');

      c.zoomToRegion(xMin: 2, xMax: 6, yMin: -1, yMax: 3, animate: false);
      await tester.pump();
      expect(c.panZoom.zoom, closeTo(animatedEnd.zoom, 1e-9));
      expect(c.panZoom.panX, closeTo(animatedEnd.panX, 1e-9));
      expect(c.panZoom.panY, closeTo(animatedEnd.panY, 1e-9));
    });

    testWidgets('rejects an empty, inverted-to-nothing or non-finite region', (
      tester,
    ) async {
      final c = await mount(tester);
      for (final bad in <List<double>>[
        [1, 1, 0, 2],
        [0, 2, 3, 3],
        [double.nan, 2, 0, 1],
        [0, double.infinity, 0, 1],
        [0, 1, double.negativeInfinity, 1],
      ]) {
        expect(
          () => c.zoomToRegion(
            xMin: bad[0],
            xMax: bad[1],
            yMin: bad[2],
            yMax: bad[3],
          ),
          throwsArgumentError,
          reason: '$bad',
        );
      }
    });

    test('throws before the controller is attached', () {
      final c = PlotController();
      addTearDown(c.dispose);
      expect(
        () => c.zoomToRegion(xMin: 0, xMax: 1, yMin: 0, yMax: 1),
        throwsStateError,
      );
    });
  });
}
