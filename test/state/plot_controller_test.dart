import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/help_overlay.dart';

void main() {
  group('PlotController', () {
    testWidgets('re-attaching to a new Plot auto-detaches the previous one', (
      tester,
    ) async {
      final controller = PlotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              controller: controller,
            ),
          ),
        ),
      );
      expect(controller.isAttached, isTrue);

      // Rebuild the same widget tree with a fresh Plot state. The
      // controller should auto-detach the previous state and re-attach
      // to the new one, instead of throwing.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              controller: controller,
            ),
          ),
        ),
      );
      expect(controller.isAttached, isTrue);
      // The controller should be usable.
      expect(() => controller.panZoom, returnsNormally);
    });

    testWidgets('setHelpOverlayVisible toggles the help overlay', (
      tester,
    ) async {
      final controller = PlotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              controller: controller,
            ),
          ),
        ),
      );
      // The overlay is not shown by default.
      expect(find.text('Controls'), findsNothing);
      controller.setHelpOverlayVisible(false);
      await tester.pump();
      expect(find.text('Controls'), findsNothing);
    });

    testWidgets(
      'setHelpOverlayVisible(true) renders dialog via PositionedOverlay',
      (tester) async {
        // HelpOverlay must not return its own Positioned, since
        // Plot mounts it inside a PositionedOverlay (Positioned.fill > Align
        // for the default centered anchor). Nesting a Positioned inside Align
        // throws at build time.
        final controller = PlotController();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 800,
                height: 600,
                child: Plot(
                  spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
                  controller: controller,
                ),
              ),
            ),
          ),
        );
        controller.setHelpOverlayVisible(true);
        await tester.pump();
        expect(find.text('Controls'), findsWidgets);
        controller.setHelpOverlayVisible(false);
        await tester.pump();
        expect(find.text('Controls'), findsNothing);
      },
    );

    testWidgets('tapping the help barrier dismisses the dialog', (
      tester,
    ) async {
      // The barrier must cover the full canvas: SizedBox.expand inside
      // the PositionedOverlay anchor. A dialog-sized barrier lets taps
      // outside fall through to the plot instead of closing.
      // Pinned on the isolated overlay: inside a full Plot the tap
      // arena is shared with the plot's own double-tap recognizer,
      // which holds resolution until its timeout elapses — bare
      // tester.pump() never advances the fake clock, so the same tap
      // is nondeterministic there by framework design.
      final config = ResolvedConfig(theme: PlotTheme.light());
      var closed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 600,
              child: Stack(
                children: [
                  HelpOverlay(config: config, onClose: () => closed++),
                ],
              ),
            ),
          ),
        ),
      );
      // Far-apart points: both must hit the full-canvas barrier.
      await tester.tapAt(const Offset(400, 10));
      await tester.pump();
      await tester.tapAt(const Offset(790, 590));
      await tester.pump();
      expect(closed, 2);
    });

    testWidgets('exposes selected series and selectedSeriesSignal', (
      tester,
    ) async {
      final controller = PlotController();
      List<PlotSeries>? callbackValue;
      bool callbackFired = false;

      final series = FunctionSeries(expression: 'x');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [series]),
              controller: controller,
            ),
          ),
        ),
      );
      // Capture the notifier ref so tearDown can removeListener after the
      // controller detaches.
      final selectedSeriesSignal = controller.signals.selectedSeries;
      selectedSeriesSignal.addListener(() {
        callbackValue = controller.selectedSeries;
        callbackFired = true;
      });
      addTearDown(() => selectedSeriesSignal.removeListener(() {}));

      expect(controller.selectedSeries, isEmpty);

      // Select programmatically
      controller.selectSeries([series]);
      await tester.pumpAndSettle();

      expect(controller.selectedSeries, [same(series)]);
      expect(callbackFired, isTrue);
      expect(callbackValue, [same(series)]);

      // Clear selection
      callbackFired = false;
      controller.selectSeries(const []);
      await tester.pumpAndSettle();

      expect(controller.selectedSeries, isEmpty);
      expect(callbackFired, isTrue);
      expect(callbackValue, isEmpty);
    });
  });
}
