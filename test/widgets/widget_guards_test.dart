import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/widgets/overlays/control_dock.dart';
import 'package:plotter/src/widgets/overlays/coordinate_readout.dart';
import 'package:plotter/src/widgets/overlays/image_editor_overlay.dart';

import '../support/overlay.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

/// Guard tests for the widgets and overlays.
void main() {
  group('PositionedOverlay edge anchors', () {
    const canvas = Size(200, 200);
    const childSize = Size(50, 30);

    Future<void> pumpAt(WidgetTester tester, Alignment alignment) async {
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: canvas.width,
            height: canvas.height,
            child: Stack(
              children: [
                PositionedOverlay(
                  position: PlotOverlayPosition.anchored(
                    alignment: alignment,
                    margin: EdgeInsets.zero,
                  ),
                  inset: EdgeInsets.zero,
                  child: SizedBox(
                    key: const ValueKey('b1-child'),
                    width: childSize.width,
                    height: childSize.height,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Offset childTopLeft(WidgetTester tester) =>
        tester.getTopLeft(find.byKey(const ValueKey('b1-child')));
    Size childSizeOf(WidgetTester tester) =>
        tester.getSize(find.byKey(const ValueKey('b1-child')));

    testWidgets('all 9 alignments keep intrinsic size', (tester) async {
      for (final alignment in const [
        Alignment.topLeft,
        Alignment.topCenter,
        Alignment.topRight,
        Alignment.centerLeft,
        Alignment.center,
        Alignment.centerRight,
        Alignment.bottomLeft,
        Alignment.bottomCenter,
        Alignment.bottomRight,
      ]) {
        await pumpAt(tester, alignment);
        expect(
          childSizeOf(tester),
          childSize,
          reason: 'child must not stretch at $alignment',
        );
      }
    });

    testWidgets('edge centers are centered, not stretched', (tester) async {
      await pumpAt(tester, Alignment.topCenter);
      expect(childTopLeft(tester), const Offset(75, 0));
      expect(childSizeOf(tester), childSize);

      await pumpAt(tester, Alignment.bottomCenter);
      expect(childTopLeft(tester), const Offset(75, 170));

      await pumpAt(tester, Alignment.centerLeft);
      expect(childTopLeft(tester), const Offset(0, 85));
      expect(childSizeOf(tester), childSize);

      await pumpAt(tester, Alignment.centerRight);
      expect(childTopLeft(tester), const Offset(150, 85));

      await pumpAt(tester, Alignment.center);
      expect(childTopLeft(tester), const Offset(75, 85));
    });

    testWidgets('corners pin to the right corner', (tester) async {
      await pumpAt(tester, Alignment.topLeft);
      expect(childTopLeft(tester), Offset.zero);

      await pumpAt(tester, Alignment.topRight);
      expect(childTopLeft(tester), const Offset(150, 0));

      await pumpAt(tester, Alignment.bottomLeft);
      expect(childTopLeft(tester), const Offset(0, 170));

      await pumpAt(tester, Alignment.bottomRight);
      expect(childTopLeft(tester), const Offset(150, 170));
    });
  });

  group('gesture-absorber semantics', () {
    testWidgets('dock buttons stay semantic buttons with tap', (tester) async {
      final handle = tester.ensureSemantics();
      final config = ResolvedConfig(theme: PlotTheme.light());
      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: false,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () {},
          ),
        ),
      );
      await tester.pump();

      expect(
        tester.getSemantics(find.byIcon(Icons.add)),
        matchesSemantics(
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.byIcon(Icons.remove)),
        matchesSemantics(
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      // Tap budget: zoom-in, zoom-out, fit, fullscreen, help. Reset
      // is disabled at identity viewport (no tap); the _wrapDock
      // absorber must contribute zero of its own.
      expect(find.semantics.byAction(SemanticsAction.tap), findsNWidgets(5));
      handle.dispose();
    });

    testWidgets('absorber wrappers add no stray tap actions', (tester) async {
      final handle = tester.ensureSemantics();
      // Legend visible (one tappable row), dock pared to zoom-only so
      // the tap-action budget is exact: legend row + zoom-in + zoom-out. The
      // plot, the panel of the legend and the three _BlockGestures absorbers
      // (trace, dock, legend) must contribute zero actions of their own.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [FunctionSeries(expression: 'x', label: 'line')],
                ),
                theme: PlotTheme.light(),
                interaction: const PlotInteraction(
                  showFitButton: false,
                  showFullscreenButton: false,
                  showHelpButton: false,
                  enableSnapToCurve: false,
                ),
                viewport: const ViewportSpec(
                  xMin: -10,
                  xMax: 10,
                  yMin: -10,
                  yMax: 10,
                  lockAspectRatio: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Hover so the trace is visible (its absorber has layout size).
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer();
      await gesture.moveTo(tester.getCenter(find.byType(Plot)));
      await tester.pump();
      expect(find.text('X'), findsOneWidget);

      expect(find.semantics.byAction(SemanticsAction.tap), findsNWidgets(3));

      await gesture.removePointer();
      handle.dispose();
    });
  });

  group('DockDivider orientation', () {
    /// Divider strips read by size: a horizontal separator in the
    /// vertical dock is wide (`dividerWidth`) and hairline (`1`). Matching by
    /// size (not color, which themes override) pins the axis — a swapped
    /// axis would read `(1, dividerWidth)`.
    final dividerWidth = const ControlDockStyle().dividerWidth;
    List<Element> dividersOf(WidgetTester tester) => find
        .byType(Container)
        .evaluate()
        .where(
          (e) =>
              tester.getSize(find.byWidget(e.widget)) == Size(dividerWidth, 1),
        )
        .toList();

    testWidgets('default dock dividers are horizontal strips', (tester) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: false,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () {},
          ),
        ),
      );

      expect(dividersOf(tester), hasLength(2));
      final swapped = find
          .byType(Container)
          .evaluate()
          .where(
            (e) =>
                tester.getSize(find.byWidget(e.widget)) ==
                Size(1, dividerWidth),
          );
      expect(swapped, isEmpty, reason: 'no vertical strip may exist');
    });

    testWidgets('custom-item dividers keep the same orientation', (
      tester,
    ) async {
      final config = ResolvedConfig(theme: PlotTheme.light());
      await tester.pumpWidget(
        _wrap(
          ControlDock(
            config: config,
            panZoom: const PanZoom(),
            isFullscreen: false,
            onZoomIn: () {},
            onZoomOut: () {},
            onResetView: () {},
            onFitToData: () {},
            onToggleFullscreen: () {},
            onToggleHelp: () {},
            customItems: [
              PlotDockItem(icon: Icons.add, onPressed: () {}, tooltip: 'a'),
              const PlotDockItem.divider(),
              PlotDockItem(icon: Icons.remove, onPressed: () {}, tooltip: 'b'),
            ],
          ),
        ),
      );

      expect(dividersOf(tester), hasLength(1));
    });
  });

  group('rebuild scope', () {
    CustomPaint painterOf<T extends CustomPainter>(WidgetTester tester) {
      final finder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is T,
      );
      expect(finder, findsOneWidget, reason: 'single $T expected');
      return tester.widget<CustomPaint>(finder);
    }

    String traceText(WidgetTester tester) {
      return tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(CoordinateReadout),
              matching: find.byType(Text),
            ),
          )
          .map((t) => t.data ?? '')
          .join('|');
    }

    Future<void> pumpPlot(
      WidgetTester tester,
      PlotController controller, {
      List<PlotSeries> series = const [],
    }) {
      final specSeries = series.isEmpty
          ? [FunctionSeries(expression: 'x', label: 'line')]
          : series;
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(series: specSeries),
                theme: PlotTheme.light(),
                interaction: const PlotInteraction(enableSnapToCurve: false),
                viewport: const ViewportSpec(
                  xMin: -10,
                  xMax: 10,
                  yMin: -10,
                  yMax: 10,
                  lockAspectRatio: false,
                ),
                controller: controller,
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('hover rebuilds overlay+trace, not chrome+static', (
      tester,
    ) async {
      final controller = PlotController();
      await pumpPlot(tester, controller);
      await tester.pump();
      await tester.pump();

      final chromeBefore = painterOf<ChromePlotPainter>(tester).painter;
      final staticBefore = painterOf<StaticPlotPainter>(tester).painter;
      final overlayBefore = painterOf<InteractiveOverlayPainter>(tester)
          .painter;

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer();
      final center = tester.getCenter(find.byType(Plot));
      await gesture.moveTo(center);
      await tester.pump();
      expect(find.text('X'), findsOneWidget);
      final textA = traceText(tester);

      // 10 scripted hover moves across the canvas.
      for (var i = 1; i <= 10; i++) {
        await gesture.moveTo(center + Offset(10.0 * i, 6.0 * i));
        await tester.pump();
      }
      final textB = traceText(tester);
      expect(textB, isNot(equals(textA)), reason: 'trace must track hover');

      expect(
        identical(painterOf<ChromePlotPainter>(tester).painter, chromeBefore),
        isTrue,
        reason: 'chrome must not rebuild on cursor moves',
      );
      expect(
        identical(painterOf<StaticPlotPainter>(tester).painter, staticBefore),
        isTrue,
        reason: 'static must not rebuild on cursor moves',
      );
      expect(
        identical(
          painterOf<InteractiveOverlayPainter>(tester).painter,
          overlayBefore,
        ),
        isFalse,
        reason: 'overlay must rebuild on cursor moves',
      );

      await gesture.removePointer();
      controller.dispose();
    });

    testWidgets('selection change rebuilds static+legend, not chrome', (
      tester,
    ) async {
      final line = FunctionSeries(expression: 'x', label: 'line');
      final controller = PlotController();
      await pumpPlot(tester, controller, series: [line]);
      await tester.pump();
      await tester.pump();
      // Flush the sampling-settle timer and any tweens so the
      // before/after snapshot below measures ONLY the selection.
      await tester.pump(const Duration(seconds: 1));

      final staticBefore = painterOf<StaticPlotPainter>(tester).painter;

      // Programmatic selection isolates the selection signal: a real
      // legend tap would also run the plot's scale-gesture cycle
      // (down+up → setState), which rebuilds everything by design.
      controller.selectSeries([line]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.selectedSeries, [same(line)]);
      expect(
        identical(painterOf<StaticPlotPainter>(tester).painter, staticBefore),
        isFalse,
        reason: 'static must rebuild so the dim applies on first tap',
      );
      // Chrome carries no selection-dependent content, but it must
      // never go stale: the painter still tracks the live viewport.
      final chromePainter =
          painterOf<ChromePlotPainter>(tester).painter as ChromePlotPainter;
      expect(chromePainter.panZoom, controller.panZoom);
      controller.dispose();
    });

    testWidgets('viewport change rebuilds chrome+static', (tester) async {
      final controller = PlotController();
      await pumpPlot(tester, controller);
      await tester.pump();
      await tester.pump();

      final chromeBefore = painterOf<ChromePlotPainter>(tester).painter;
      final staticBefore = painterOf<StaticPlotPainter>(tester).painter;

      controller.zoomIn();
      await tester.pump();

      expect(
        identical(painterOf<ChromePlotPainter>(tester).painter, chromeBefore),
        isFalse,
        reason: 'chrome must rebuild on viewport change',
      );
      expect(
        identical(painterOf<StaticPlotPainter>(tester).painter, staticBefore),
        isFalse,
        reason: 'static must rebuild on viewport change',
      );
      controller.dispose();
    });

    testWidgets('snap change drives overlay+trace, not chrome+static', (
      tester,
    ) async {
      final controller = PlotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [FunctionSeries(expression: 'x', label: 'line')],
                ),
                theme: PlotTheme.light(),
                interaction: const PlotInteraction(enableSnapToCurve: true),
                viewport: const ViewportSpec(
                  xMin: -10,
                  xMax: 10,
                  yMin: -10,
                  yMax: 10,
                  lockAspectRatio: false,
                ),
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final chromeBefore = painterOf<ChromePlotPainter>(tester).painter;
      final staticBefore = painterOf<StaticPlotPainter>(tester).painter;

      // Hover near the y=x curve: snap engages.
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer();
      await gesture.moveTo(tester.getCenter(find.byType(Plot)));
      await tester.pump();
      expect(
        controller.cursorSnap,
        isNotNull,
        reason: 'hovering the curve must snap',
      );
      final overlaySnapped = painterOf<InteractiveOverlayPainter>(tester)
          .painter;

      // Leaving clears the snap: overlay reacts, chrome/static sit out.
      await gesture.removePointer();
      await tester.pump();
      expect(controller.cursorSnap, isNull);

      expect(
        identical(
          painterOf<InteractiveOverlayPainter>(tester).painter,
          overlaySnapped,
        ),
        isFalse,
        reason: 'overlay must rebuild on snap change',
      );
      expect(
        identical(painterOf<ChromePlotPainter>(tester).painter, chromeBefore),
        isTrue,
      );
      expect(
        identical(painterOf<StaticPlotPainter>(tester).painter, staticBefore),
        isTrue,
      );
      controller.dispose();
    });
  });

  group('SoC PoiDetailCardOverlay', () {
    PoiHit hit() => PoiHit(
      point: const SampledPoint(x: 1, y: 0, valid: true, poiKind: PoiKind.root),
      series: FunctionSeries(expression: 'x^2 - 1', label: 'parabola'),
    );

    testWidgets('tracks the poi signal', (tester) async {
      final poiSignal = ValueNotifier<PoiHit?>(null);
      addTearDown(poiSignal.dispose);
      final config = ResolvedConfig();
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 800,
            height: 600,
            child: Stack(
              children: [
                buildOverlay(
                  const PoiDetailCardOverlay(),
                  config: config,
                  activePoi: poiSignal,
                  clearPoiSelection: () => poiSignal.value = null,
                ),
              ],
            ),
          ),
        ),
      );
      // The card widget itself is always in the tree (it renders
      // an empty frame when poi is null) — content pins visibility.
      expect(find.text('Root'), findsNothing);

      poiSignal.value = hit();
      await tester.pump();
      expect(find.byType(PoiDetailCard), findsOneWidget);
      expect(find.text('Root'), findsOneWidget);

      poiSignal.value = null;
      await tester.pump();
      expect(find.text('Root'), findsNothing);
    });
  });

  group('ImageEditorOverlay clipping', () {
    testWidgets('body stack clips off-canvas overflow', (tester) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(400, 300),
      );
      // Miles off-canvas: without a clip the body would paint (and
      // hit-test) far outside the overlay bounds.
      final img = ImageSeries(
        center: PlotPoint.at(1000, 1000),
        width: 0.5,
        height: 0.5,
        interactive: true,
      );
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 400,
            height: 300,
            child: ImageEditorOverlay(interactiveImages: [img], ctx: ctx),
          ),
        ),
      );
      expect(find.byType(ClipRect), findsOneWidget);
    });
  });
}
