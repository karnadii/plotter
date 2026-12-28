import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/widgets/overlays/pinch_zoom_overlay.dart';
import 'package:plotter/src/state/viewport_manager.dart';

void main() {
  group('PinchZoomOverlay', () {
    testWidgets('renders without crashing in a real plot', (
      WidgetTester tester,
    ) async {
      // Mounted via the plot's overlay stack in a full Plot widget.
      // Asserts the overlay co-exists with the rest of the plot.
      // The "shows during pinch" path is exercised via real two-finger
      // gestures in the example app; widget tests can't easily
      // simulate the multi-pointer arena reliably.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
                theme: PlotTheme.light(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(PinchZoomOverlay),
        findsOneWidget,
        reason: 'PinchZoomOverlay is mounted in the plot overlay stack',
      );
    });

    testWidgets('pill renders near a corner focal point without crashing', (
      WidgetTester tester,
    ) async {
      // The pill must be a direct Positioned child of the Stack: an
      // intermediate LayoutBuilder/RenderObjectWidget between them
      // throws Incorrect-use-of-ParentDataWidget on the first pinch
      // frame (the idle path returns a shrink box and stays green).
      final viewportManager = ViewportManager(
        config: ResolvedConfig(theme: PlotTheme.light()),
      );
      viewportManager.attach(tester);
      addTearDown(viewportManager.dispose);
      final handler = InteractionHandler.local(viewportManager);
      addTearDown(handler.dispose);
      handler.onScaleStart(
        ScaleStartDetails(
          localFocalPoint: const Offset(195, 195),
          pointerCount: 2,
        ),
        const Size(200, 200),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Stack(
                children: [
                  PinchZoomOverlay(
                    interactionHandler: handler,
                    panZoom: viewportManager.panZoom,
                    style: const PinchZoomOverlayStyle(),
                    canvasSize: const Size(200, 200),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('x1.0'), findsOneWidget);
    });
  });
}
