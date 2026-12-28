import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderCustomPaint;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/state/viewport_manager.dart';

void main() {
  group('Plot Constructor', () {
    testWidgets('Plot creates widget with interactivity enabled', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(
                series: [FunctionSeries(expression: 'x^2', label: 'x^2')],
              ),
              theme: PlotTheme.light(),
            ),
          ),
        ),
      );

      expect(find.byType(Plot), findsOneWidget);
      expect(find.byType(CustomPaint), findsAtLeastNWidgets(1));
    });

    testWidgets('Plot creates widget with interactivity disabled', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(
                series: [FunctionSeries(expression: 'sin(x)', label: 'sin(x)')],
              ),
              interaction: const PlotInteraction(
                enablePan: false,
                enableZoom: false,
              ),
              theme: PlotTheme.light(),
            ),
          ),
        ),
      );

      expect(find.byType(Plot), findsOneWidget);
      expect(find.byType(CustomPaint), findsAtLeastNWidgets(1));
    });

    test('ResolvedConfig effective controls resolve correctly', () {
      final interactiveConfig = ResolvedConfig(theme: PlotTheme.light());
      final staticConfig = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(enablePan: false, enableZoom: false),
      );

      expect(interactiveConfig.interaction.enablePan, isTrue);
      expect(interactiveConfig.interaction.enableZoom, isTrue);
      expect(interactiveConfig.effectiveShowZoomControls, isTrue);

      expect(staticConfig.interaction.enablePan, isFalse);
      expect(staticConfig.interaction.enableZoom, isFalse);
      expect(staticConfig.effectiveShowZoomControls, isFalse);
    });

    test('effectiveShowZoomControls returns false when zoom is disabled', () {
      final configWithZoom = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(
          enableZoom: true,
          showZoomControls: true,
        ),
      );

      final configWithoutZoom = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(
          enableZoom: false,
          showZoomControls: true,
        ),
      );

      expect(configWithZoom.effectiveShowZoomControls, isTrue);
      expect(configWithoutZoom.effectiveShowZoomControls, isFalse);
    });
  });

  group('Plot Fullscreen', () {
    testWidgets('Plot renders fullscreen button when enabled', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
              theme: PlotTheme.light(),
              interaction: const PlotInteraction(showFullscreenButton: true),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.fullscreen), findsOneWidget);
    });

    testWidgets('Plot does not render fullscreen button when disabled', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
              theme: PlotTheme.light(),
              interaction: const PlotInteraction(showFullscreenButton: false),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.fullscreen), findsNothing);
    });

    testWidgets('Plot with showFullscreenButton: false does NOT show exit icon '
        '(isFullscreen is independent of effectiveShowFullscreenButton)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
              theme: PlotTheme.light(),
              interaction: const PlotInteraction(showFullscreenButton: false),
            ),
          ),
        ),
      );

      // Neither the entry icon nor the exit icon should be present.
      expect(find.byIcon(Icons.fullscreen), findsNothing);
      expect(find.byIcon(Icons.fullscreen_exit), findsNothing);
    });

    testWidgets('fullscreen route shows the exit icon regardless of '
        'showFullscreenButton? No — entry requires button or controller', (
      WidgetTester tester,
    ) async {
      final controller = PlotController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
              theme: PlotTheme.light(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.toggleFullscreen();
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
    });
  });

  group('Plot keyboard input', () {
    Future<PlotController> pumpPlot(
      WidgetTester tester, {
      PlotController? controller,
      bool autofocus = false,
    }) async {
      controller ??= PlotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              interaction: PlotInteraction(autofocus: autofocus),
              viewport: const ViewportSpec.square(10),
              theme: PlotTheme.light(),
              controller: controller,
            ),
          ),
        ),
      );
      return controller;
    }

    testWidgets('arrow keys pan the viewport after focus is requested', (
      WidgetTester tester,
    ) async {
      final controller = await pumpPlot(tester);
      final before = controller.panZoom;

      controller.requestKeyboardFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      final afterRight = controller.panZoom;
      expect(afterRight.panX, greaterThan(before.panX));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      final afterUp = controller.panZoom;
      expect(afterUp.panY, greaterThan(afterRight.panY));
    });

    testWidgets('arrow Left and Down pan the viewport (regression)', (
      WidgetTester tester,
    ) async {
      final controller = await pumpPlot(tester);
      final before = controller.panZoom;

      controller.requestKeyboardFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      final afterLeft = controller.panZoom;
      expect(
        afterLeft.panX,
        lessThan(before.panX),
        reason: 'ArrowLeft should pan the viewport in the -X direction',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      final afterDown = controller.panZoom;
      expect(
        afterDown.panY,
        lessThan(afterLeft.panY),
        reason: 'ArrowDown should pan the viewport in the -Y direction',
      );
    });

    testWidgets('+ and - zoom the viewport after focus is requested', (
      WidgetTester tester,
    ) async {
      final controller = await pumpPlot(tester);
      final before = controller.panZoom;

      controller.requestKeyboardFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pumpAndSettle();
      expect(controller.panZoom.zoom, greaterThan(before.zoom));

      await tester.sendKeyEvent(LogicalKeyboardKey.minus);
      await tester.pumpAndSettle();
      expect(controller.panZoom.zoom, lessThan(before.zoom + 0.0001));
    });

    testWidgets('R resets the viewport after focus is requested', (
      WidgetTester tester,
    ) async {
      final controller = await pumpPlot(tester);
      controller.requestKeyboardFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(controller.panZoom.panX, isNot(0.0));

      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pumpAndSettle();
      expect(controller.panZoom.zoom, isNot(1.0));

      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.pumpAndSettle();

      expect(controller.panZoom.panX, equals(0.0));
      expect(controller.panZoom.zoom, equals(1.0));
    });

    testWidgets(
      'autofocus: true receives key events without manual focus request',
      (WidgetTester tester) async {
        final controller = await pumpPlot(tester, autofocus: true);
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(controller.panZoom.panX, greaterThan(0.0));
      },
    );

    testWidgets('first pointer-down requests focus (no autofocus needed)', (
      WidgetTester tester,
    ) async {
      final controller = await pumpPlot(tester);
      await tester.pump();

      await tester.tap(find.byType(Plot));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(controller.panZoom.panX, greaterThan(0.0));
    });

    testWidgets('Arrow-up pans Y by a Y-derived step, not an X-derived one', (
      WidgetTester tester,
    ) async {
      // The default ViewportSpec() is symmetric (-10..10 on both axes).
      // To exercise the arrow-key pan we need an asymmetric viewport: X span 20,
      // Y span 2. Before the fix, ArrowUp shifted panY by 5% of the
      // X span (= 1.0), i.e. 50% of the visible Y range. After the
      // fix, ArrowUp shifts panY by 5% of the Y span (= 0.1).
      final controller = PlotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              interaction: const PlotInteraction(autofocus: true),
              viewport: const ViewportSpec(
                xMin: -10,
                xMax: 10,
                yMin: -1,
                yMax: 1,
              ),
              theme: PlotTheme.light(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pump();
      final before = controller.panZoom;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      final afterUp = controller.panZoom;
      final deltaY = afterUp.panY - before.panY;
      // Y span is 2; panStepY = 2 * 0.05 = 0.1.
      expect(deltaY, closeTo(0.1, 0.001));
    });

    test('PlotController.requestKeyboardFocus throws when not attached', () {
      final controller = PlotController();
      expect(
        () => controller.requestKeyboardFocus(),
        throwsA(isA<StateError>()),
      );
    });

    test('PlotController.mutatePanZoom throws when not attached', () {
      final controller = PlotController();
      expect(
        () => controller.mutatePanZoom((vp) => vp),
        throwsA(isA<StateError>()),
      );
    });

    testWidgets(
      'PlotController.mutatePanZoom invokes the mutator with current state',
      (tester) async {
        late PanZoom captured;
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
        controller.mutatePanZoom((vp) {
          captured = vp;
          return vp.copyWith(zoom: 2.5);
        });
        expect(captured, isNotNull);
        expect(controller.panZoom.zoom, equals(2.5));
      },
    );

    testWidgets('PlotController.mutatePanZoom clamps by default', (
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
      controller.mutatePanZoom((vp) => vp.copyWith(panX: double.infinity));
      expect(
        controller.panZoom.panX.isFinite,
        isTrue,
        reason: 'mutatePanZoom clamps NaN/inf by default',
      );
    });

    testWidgets(
      'PlotController.mutatePanZoom: post-clamp sanitizes the viewport',
      (tester) async {
        var callbacks = 0;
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
        // Capture the notifier ref so tearDown can removeListener after the
        // controller detaches.
        final panZoomSignal = controller.signals.panZoom;
        panZoomSignal.addListener(() => callbacks++);
        addTearDown(() => panZoomSignal.removeListener(() => callbacks++));
        // The mutator returns an unclamped inf; the post-clamp pass
        // sanitizes it to a finite value. Both writes fire the
        // listener — listeners should treat them as one logical
        // change.
        controller.mutatePanZoom((vp) => vp.copyWith(panX: double.infinity));
        expect(controller.panZoom.panX.isFinite, isTrue);
        expect(callbacks, greaterThanOrEqualTo(1));
      },
    );

    testWidgets(
      'PlotController.mutatePanZoom bypassClamp:true skips clamping',
      (tester) async {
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
        controller.mutatePanZoom(
          (vp) => vp.copyWith(panX: 9999.0),
          bypassClamp: true,
        );
        expect(controller.panZoom.panX, 9999.0);
      },
    );
  });

  group('Selection toggle / select', () {
    testWidgets('selectSeries is idempotent and clears with null', (
      WidgetTester tester,
    ) async {
      final viewportManager = ViewportManager(
        config: ResolvedConfig(
          viewport: ViewportSpec(
            xMin: -10.0,
            xMax: 10.0,
            yMin: -10.0,
            yMax: 10.0,
            lockAspectRatio: false,
          ),
          interaction: PlotInteraction(
            enablePan: false,
            enableZoom: false,
            enableCrosshair: false,
            enableSnapToCurve: false,
          ),
        ),
      );
      viewportManager.attach(tester);
      addTearDown(viewportManager.dispose);

      final handler = InteractionHandler.local(viewportManager);
      final series = FunctionSeries(expression: 'x');

      handler.selectSeries([series]);
      expect(handler.selectedSeries, [same(series)]);

      handler.selectSeries([series]);
      expect(handler.selectedSeries, [
        same(series),
      ], reason: 'selectSeries is idempotent; same series stays selected');

      handler.selectSeries(const []);
      expect(handler.selectedSeries, isEmpty);
    });

    testWidgets('toggleSeries flips selection state on repeated calls', (
      WidgetTester tester,
    ) async {
      final viewportManager = ViewportManager(
        config: ResolvedConfig(
          viewport: ViewportSpec(
            xMin: -10.0,
            xMax: 10.0,
            yMin: -10.0,
            yMax: 10.0,
            lockAspectRatio: false,
          ),
          interaction: PlotInteraction(
            enablePan: false,
            enableZoom: false,
            enableCrosshair: false,
            enableSnapToCurve: false,
          ),
        ),
      );
      viewportManager.attach(tester);
      addTearDown(viewportManager.dispose);

      final handler = InteractionHandler.local(viewportManager);
      final series = FunctionSeries(expression: 'x');

      expect(handler.selectedSeries, isEmpty);
      handler.toggleSeries(series);
      expect(handler.selectedSeries, [same(series)]);
      handler.toggleSeries(series);
      expect(handler.selectedSeries, isEmpty);
    });

    testWidgets('selection MOVES between structurally equal series', (
      WidgetTester tester,
    ) async {
      // FunctionSeries is Equatable: two distinct instances with equal
      // fields compare ==. ValueNotifier skips its notification when the
      // new value == the old one, so a naive assignment would make
      // selecting the twin while one is already selected a silent no-op.
      final viewportManager = ViewportManager(
        config: ResolvedConfig(
          viewport: ViewportSpec(
            xMin: -10.0,
            xMax: 10.0,
            yMin: -10.0,
            yMax: 10.0,
            lockAspectRatio: false,
          ),
          interaction: PlotInteraction(
            enablePan: false,
            enableZoom: false,
            enableCrosshair: false,
            enableSnapToCurve: false,
          ),
        ),
      );
      viewportManager.attach(tester);
      addTearDown(viewportManager.dispose);

      final handler = InteractionHandler.local(viewportManager);
      final a = FunctionSeries(expression: 'x');
      final b = FunctionSeries(expression: 'x');
      expect(a, equals(b));
      expect(identical(a, b), isFalse);

      handler.selectSeries([a]);
      expect(handler.selectedSeries, [same(a)]);

      handler.selectSeries([b]);
      expect(
        handler.selectedSeries,
        [same(b)],
        reason:
            'selecting a structurally equal twin must MOVE the selection '
            'to the new instance',
      );

      // Toggle uses identity too: toggling b clears, toggling the twin
      // of b selects it instead of clearing.
      handler.toggleSeries(b);
      expect(handler.selectedSeries, isEmpty);
      handler.toggleSeries(a);
      expect(handler.selectedSeries, [same(a)]);

      // Listener sequence: every state change notifies exactly once —
      // a twin move must never publish an empty selection in between.
      final observed = <List<PlotSeries>>[];
      handler.selectedSeriesSignal.addListener(
        () => observed.add(handler.selectedSeries),
      );
      handler.selectSeries([b]);
      handler.selectSeries(const []);
      expect(
        observed,
        [
          [same(b)],
          isEmpty,
        ],
        reason:
            'moving to a structural twin notifies once with the NEW '
            'series; clearing notifies once with none',
      );
    });

    testWidgets('twin selection move keeps the highlight applied and '
        'never emits a deselection', (WidgetTester tester) async {
      // The null-bridge regression: routing A → null → B through a plain
      // ValueNotifier made the highlight tween start toward 0 on the
      // null event; the B event then saw the value still at 1.0 and did
      // not reverse it, so the dim faded away while B stayed selected.
      // External listeners also observed a spurious deselection.
      final a = FunctionSeries(expression: 'x');
      final b = FunctionSeries(expression: 'x');

      final controller = PlotController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(series: [a, b]),
                controller: controller,
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 20 && tester.binding.hasScheduledFrame; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      final events = <List<PlotSeries>>[];
      controller.signals.selectedSeries.addListener(
        () => events.add(controller.signals.selectedSeries.value),
      );

      StaticPlotPainter? painter;
      void walk(RenderObject ro) {
        if (ro is RenderCustomPaint && ro.painter is StaticPlotPainter) {
          painter = ro.painter as StaticPlotPainter;
          return;
        }
        ro.visitChildren(walk);
      }

      // Select A and let the 200ms highlight tween finish over real
      // frame steps.
      controller.selectSeries([a]);
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      walk(tester.renderObject(find.byType(Plot)));
      expect(events, [
        [same(a)],
      ]);
      expect(
        painter!.nonSelectedAlpha,
        closeTo(InteractionHandler.dimmedAlpha, 1e-9),
      );

      // Move to the structural twin B: exactly ONE event carrying B —
      // no empty selection — and the dim must NOT fade afterwards.
      controller.selectSeries([b]);
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      walk(tester.renderObject(find.byType(Plot)));
      expect(events, [
        [same(a)],
        [same(b)],
      ], reason: 'the move publishes only the new series');
      expect(
        painter!.nonSelectedAlpha,
        closeTo(InteractionHandler.dimmedAlpha, 1e-9),
        reason:
            'B stays selected, so non-selected series must still render '
            'dimmed after the tween window',
      );
    });

    // SelectedSeriesPill was retired with the controller-driven
    // selection overlay (commit 4df4cc4); the clamp logic it guarded no
    // longer exists, so the placeholder was removed rather than left
    // skipped. Selection edge behaviour is covered by the twin test
    // above and by the selection-overlay widget tests.
  });
}
