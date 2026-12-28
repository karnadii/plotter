import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  late PlotController controller;
  setUp(() => controller = PlotController());
  tearDown(() => controller.dispose());

  const square = ViewportSpec.square(10);
  const decades = ViewportSpec(xMin: 1, xMax: 1e4, yMin: 1, yMax: 1e4);
  const logLog = ScaleSpec(
    xScale: ScaleType.logarithmic,
    yScale: ScaleType.logarithmic,
  );

  Plot plot({
    PlotInteraction interaction = const PlotInteraction(autofocus: true),
    ViewportSpec viewport = square,
    ScaleSpec? scale,
  }) => Plot(
    controller: controller,
    spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
    viewport: viewport,
    scale: scale,
    interaction: interaction,
  );

  Future<void> show(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pumpAndSettle();
  }

  Future<void> wheel(
    WidgetTester tester, {
    Offset? at,
    double delta = -100,
  }) async {
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      mouse.hover(at ?? tester.getCenter(find.byType(Plot))),
    );
    await tester.sendEventToBinding(mouse.scroll(Offset(0, delta)));
    await tester.pump();
  }

  group('the wheel', () {
    testWidgets('zooms around the pointer', (tester) async {
      await show(tester, plot());
      final box = tester.getRect(find.byType(Plot));
      await wheel(tester, at: box.topLeft + const Offset(1, 1));
      expect(controller.panZoom.zoom, closeTo(1.2, 1e-9));
      expect(controller.renderedBounds.xMin, closeTo(-10, 0.05));
      expect(controller.renderedBounds.yMax, closeTo(10, 0.05));
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });

    testWidgets('is one step for undo', (tester) async {
      await show(tester, plot());
      for (var i = 0; i < 4; i++) {
        await wheel(tester);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(controller.panZoom.zoom, greaterThan(2));
      // Even before the wheel has come to rest.
      controller.undo();
      await tester.pumpAndSettle();
      expect(controller.panZoom, const PanZoom());
    });

    for (final (name, interaction, scrolled) in const [
      ('zooms and leaves the page', PlotInteraction(), 0),
      ('without zoom', PlotInteraction(enableZoom: false), 100),
      ('without wheel zoom', PlotInteraction(enableScrollZoom: false), 100),
      ('at the end of the zoom', PlotInteraction(minZoom: 1), 100),
    ]) {
      testWidgets('on a page: $name', (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        await show(
          tester,
          ListView(
            controller: scroll,
            children: [
              SizedBox(height: 300, child: plot(interaction: interaction)),
              const SizedBox(height: 2000),
            ],
          ),
        );
        await wheel(tester, delta: 100);
        await tester.pumpAndSettle(const Duration(seconds: 1));
        expect(scroll.offset, scrolled);
      });
    }

    testWidgets('and a trackpad in the browser zoom too', (tester) async {
      await show(tester, plot());
      await tester.sendEventToBinding(
        PointerScaleEvent(
          position: tester.getCenter(find.byType(Plot)),
          scale: 1.5,
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(controller.panZoom.zoom, closeTo(1.5, 1e-9));
    });
  });

  group('the keyboard', () {
    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    testWidgets('moves the view by a twentieth', (tester) async {
      await show(tester, plot());
      final width = controller.renderedBounds;
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(
        controller.panZoom.panX,
        closeTo((width.xMax - width.xMin) / 20, 1e-9),
      );
    });

    testWidgets('moves a log axis by a part of its decades', (tester) async {
      await show(tester, plot(viewport: decades, scale: logLog));
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(controller.panZoom.panY, closeTo(0.2, 1e-9));
      expect(controller.renderedBounds.yMax, closeTo(15848.9, 1));
    });

    testWidgets('loses no quick presses', (tester) async {
      await show(tester, plot());
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      final shown = controller.renderedBounds;
      expect(
        controller.panZoom.panX,
        closeTo((shown.xMax - shown.xMin) / 4, 1e-6),
      );
    });

    testWidgets('goes on while a key is held', (tester) async {
      await show(tester, plot());
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      final shown = controller.renderedBounds;
      expect(
        controller.panZoom.panX,
        closeTo((shown.xMax - shown.xMin) * 3 / 20, 1e-6),
      );
    });

    testWidgets('leaves the shortcuts of the app and browser alone', (
      tester,
    ) async {
      await show(tester, plot());
      await press(tester, LogicalKeyboardKey.equal);
      final zoomed = controller.panZoom;
      expect(zoomed.zoom, closeTo(1.5, 1e-9));
      for (final key in [
        LogicalKeyboardKey.keyR,
        LogicalKeyboardKey.minus,
        LogicalKeyboardKey.equal,
        LogicalKeyboardKey.arrowLeft,
      ]) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(key);
        await tester.sendKeyUpEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(controller.panZoom, zoomed);
      }
    });

    testWidgets('undoes and redoes', (tester) async {
      await show(tester, plot());
      await press(tester, LogicalKeyboardKey.equal);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await press(tester, LogicalKeyboardKey.keyZ);
      expect(controller.panZoom.zoom, 1);
      await press(tester, LogicalKeyboardKey.keyY);
      expect(controller.panZoom.zoom, closeTo(1.5, 1e-9));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    });

    testWidgets('understands + and ? by what they mean', (tester) async {
      await show(tester, plot());
      // A German keyboard has them on other keys.
      await tester.sendKeyEvent(
        LogicalKeyboardKey.bracketRight,
        character: '+',
      );
      await tester.pumpAndSettle();
      expect(controller.panZoom.zoom, closeTo(1.5, 1e-9));
      await tester.sendKeyEvent(LogicalKeyboardKey.minus, character: '?');
      await tester.pumpAndSettle();
      expect(controller.panZoom.zoom, closeTo(1.5, 1e-9));
    });

    testWidgets('does what the plot allows', (tester) async {
      await show(
        tester,
        plot(
          interaction: const PlotInteraction(
            autofocus: true,
            enablePan: false,
            enableZoom: false,
          ),
        ),
      );
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.equal);
      expect(controller.panZoom, const PanZoom());
    });
  });

  group('fingers', () {
    Future<void> pinch(WidgetTester tester) async {
      final center = tester.getCenter(find.byType(Plot));
      final a = await tester.startGesture(
        center - const Offset(50, 0),
        pointer: 1,
      );
      final b = await tester.startGesture(
        center + const Offset(50, 0),
        pointer: 2,
      );
      for (var i = 0; i < 10; i++) {
        await a.moveBy(const Offset(-10, 0));
        await b.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
    }

    testWidgets('pinch a log axis around the place between them', (
      tester,
    ) async {
      await show(tester, plot(viewport: decades, scale: logLog));
      await pinch(tester);
      final shown = controller.renderedBounds;
      expect(controller.panZoom.zoom, greaterThan(1.5));
      // The middle of 1 to 10000 is 100.
      expect(shown.xMin * shown.xMax, closeTo(1e4, 2e3));
      expect(shown.yMin * shown.yMax, closeTo(1e4, 2e3));
    });

    testWidgets('pinch without moving when only zoom is allowed', (
      tester,
    ) async {
      await show(
        tester,
        plot(interaction: const PlotInteraction(enablePan: false)),
      );
      await pinch(tester);
      expect(controller.panZoom.zoom, greaterThan(1.5));
      expect(controller.panZoom.panX, closeTo(0, 0.2));
    });
  });

  group('without a size of its own', () {
    testWidgets('a plot in a list is three quarters as high as wide', (
      tester,
    ) async {
      await show(
        tester,
        ListView(
          children: [
            plot(),
            StaticPlot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
            ),
          ],
        ),
      );
      expect(tester.getSize(find.byType(Plot)), const Size(800, 600));
    });

    testWidgets('and in a row its width follows the height', (tester) async {
      await show(tester, Row(children: [SizedBox(height: 300, child: plot())]));
      expect(tester.getSize(find.byType(Plot)), const Size(400, 300));
    });
  });
}
