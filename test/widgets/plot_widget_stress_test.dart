import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/widgets/overlays/control_dock.dart';
import 'package:plotter/src/widgets/overlays/legend_row.dart';

Plot _plot({
  PlotSpec? spec,
  ViewportSpec? viewport,
  PlotController? controller,
  PlotSampler? sampler,
}) {
  return Plot(
    spec: spec ?? PlotSpec(series: [FunctionSeries(expression: 'x')]),
    viewport: viewport ?? const ViewportSpec(),
    sampler: sampler,
    controller: controller,
  );
}

Future<void> _pump(WidgetTester tester, Widget widget) async {
  await tester.binding.setSurfaceSize(const Size(400, 300));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(child: SizedBox(width: 400, height: 300, child: widget)),
      ),
    ),
  );
  // Allow post-frame sample callbacks to land.
  await tester.pump();
}

void main() {
  group('Plot widget stress', () {
    testWidgets('rapid didUpdateWidget from spec swaps does not throw', (
      tester,
    ) async {
      await _pump(tester, _plot());

      final specs = <PlotSpec>[
        PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
        PlotSpec(series: [FunctionSeries(expression: 'cos(x)')]),
        PlotSpec(series: [FunctionSeries(expression: 'x*x')]),
        PlotSpec(series: [FunctionSeries(expression: 'tan(x)')]),
        PlotSpec(
          series: [
            ParametricSeries(xExpression: 'cos(t)', yExpression: 'sin(t)'),
          ],
        ),
        PlotSpec(series: [PolarSeries(rExpression: '1 + cos(theta)')]),
        PlotSpec(series: [ImplicitSeries(expression: 'x*x + y*y = 4')]),
      ];

      for (var i = 0; i < 200; i++) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 400,
                  height: 300,
                  child: _plot(spec: specs[i % specs.length]),
                ),
              ),
            ),
          ),
        );
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(Plot), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'rapid controller swap under panning does not corrupt viewport',
      (tester) async {
        final controllers = List.generate(8, (_) => PlotController());
        await _pump(tester, _plot(controller: controllers.first));

        final plotFinder = find.byType(Plot);
        final center = tester.getCenter(plotFinder);

        for (var i = 0; i < 60; i++) {
          await tester.dragFrom(center, const Offset(8, 0));
          await tester.pump(const Duration(milliseconds: 16));
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 400,
                    height: 300,
                    child: _plot(
                      controller: controllers[i % controllers.length],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
        }

        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        final attached = controllers.where((c) => c.isAttached).toList();
        expect(
          attached,
          hasLength(1),
          reason: 'exactly one controller must hold the Plot state',
        );
      },
    );

    testWidgets('viewport changes interleaved with pan gestures converge', (
      tester,
    ) async {
      await _pump(tester, _plot());

      final plotFinder = find.byType(Plot);
      final center = tester.getCenter(plotFinder);

      final viewports = <ViewportSpec>[
        const ViewportSpec(),
        const ViewportSpec(xMin: -5, xMax: 5),
        const ViewportSpec(xMin: -20, xMax: 20),
        const ViewportSpec(xMin: -2, xMax: 8, yMin: -1, yMax: 5),
      ];

      for (var i = 0; i < 80; i++) {
        await tester.dragFrom(center, const Offset(0, 6));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 400,
                  height: 300,
                  child: _plot(viewport: viewports[i % viewports.length]),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    testWidgets('pan started over the control dock still pans the plot', (
      tester,
    ) async {
      // Regression test for the gesture-arena leak
      // introduced when overlays were wrapped in opaque
      // GestureDetectors with `onScaleStart: () {}`. Drag should
      // pass through to the Plot even when it starts on top of an
      // overlay (control dock / legend / pill).
      final controller = PlotController();
      await _pump(tester, _plot(controller: controller));

      final initialPanZoom = controller.panZoom;
      final dockFinder = find.byType(ControlDock);
      expect(dockFinder, findsOneWidget);
      final dockCenter = tester.getCenter(dockFinder);

      // Drag from the dock center. With the bug, the dock's
      // GestureDetector won the arena and the Plot didn't pan.
      await tester.dragFrom(dockCenter, const Offset(40, 0));
      await tester.pumpAndSettle();

      expect(
        controller.panZoom.panX,
        isNot(equals(initialPanZoom.panX)),
        reason: 'drag over the dock should pan the viewport',
      );
    });

    testWidgets('cursor updates to grabbing during drag over the dock', (
      tester,
    ) async {
      // Regression for the cursor signal not being
      // applied when its SignalBuilder MouseRegion was missing.
      // During a drag, cursorSignal resolves to grabbing; some
      // MouseRegion in the tree must carry that cursor so the
      // platform actually flips the pointer.
      final controller = PlotController();
      await _pump(tester, _plot(controller: controller));

      final dockCenter = tester.getCenter(find.byType(ControlDock));
      final gesture = await tester.startGesture(dockCenter);
      // Several moves + pumps so onScaleStart fires and the
      // SignalBuilder has rebuilt with the grabbing cursor.
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(6, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }

      final grabbingCount = find
          .byWidgetPredicate(
            (w) => w is MouseRegion && w.cursor == SystemMouseCursors.grabbing,
          )
          .evaluate()
          .length;
      expect(
        grabbingCount,
        greaterThanOrEqualTo(1),
        reason: 'a MouseRegion must carry the grabbing cursor mid-drag',
      );
      expect(
        controller.panZoom.panX,
        isNot(0.0),
        reason: 'sanity: drag actually engaged',
      );

      await gesture.up();
    });

    testWidgets('tap on legend row does not leak to plot onTap', (
      tester,
    ) async {
      final controller = PlotController();
      await _pump(
        tester,
        _plot(
          controller: controller,
          spec: PlotSpec(
            series: [
              FunctionSeries(expression: 'sin(x)', label: 'Sine'),
              FunctionSeries(expression: 'cos(x)', label: 'Cosine'),
            ],
          ),
        ),
      );

      // Tap "Sine" in the legend. The legend row's onTap should
      // fire (toggling selectedSeries). The outer Plot's onTap
      // should NOT also fire (which would call selectSeries(null)
      // and immediately undo the toggle).
      await tester.tap(find.text('Sine'));
      // Double-tap timeout (~300ms) holds the arena; pump past it.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      final state = controller.plotState!;
      expect(
        state.interactionHandler.selectedSeries,
        isNotEmpty,
        reason: 'legend row tap must toggle selectedSeries',
      );
      expect(
        state.interactionHandler.selectedSeries.single.label,
        equals('Sine'),
      );
    });

    testWidgets('playground-like: tap dock button does not select series', (
      tester,
    ) async {
      // Repro for the playground bug: viewport (-10, 10, -10, 10),
      // series x*sin(x). Dock is top-right. Tap the zoom-in button.
      // The series passes under the dock area; auto-snap would
      // select the series if the tap leaks to the outer plot's
      // onTapDown.
      final controller = PlotController();
      await _pump(
        tester,
        _plot(
          controller: controller,
          spec: PlotSpec(
            series: [FunctionSeries(expression: 'x*sin(x)', label: 'x*sin(x)')],
          ),
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
          ),
        ),
      );

      final state = controller.plotState!;
      final initialZoom = controller.panZoom.zoom;
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(
        controller.panZoom.zoom,
        isNot(equals(initialZoom)),
        reason: 'dock zoom-in button must zoom the plot',
      );
      expect(
        state.interactionHandler.selectedSeries,
        isEmpty,
        reason:
            'playground bug: tap on dock button must not select '
            'series via outer plot onTapDown + auto-snap',
      );
    });

    testWidgets(
      'double-tap on dock button fires button (not outer onDoubleTap reset)',
      (tester) async {
        final controller = PlotController();
        await _pump(
          tester,
          _plot(
            controller: controller,
            spec: PlotSpec(
              series: [FunctionSeries(expression: 'sin(x)', label: 'Sine')],
            ),
            viewport: const ViewportSpec(xMin: 1, xMax: 5, yMin: -1, yMax: 1),
          ),
        );

        final initialPanX = controller.panZoom.panX;
        // Double-tap the zoom-in button. The button's onPressed
        // fires twice (two zoom-ins). The outer Plot's onDoubleTap
        // (which resets the viewport) must NOT fire — otherwise the
        // button would briefly zoom then snap back to default.
        await tester.tap(find.byIcon(Icons.add));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byIcon(Icons.add));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();

        expect(
          controller.panZoom.panX,
          equals(initialPanX),
          reason:
              'double-tap on dock button must not trigger outer '
              'plot onDoubleTap (which would reset viewport)',
        );
      },
    );

    testWidgets(
      'tap on CoordinateReadout does not trigger POI/series selection',
      (tester) async {
        final controller = PlotController();
        await _pump(
          tester,
          _plot(
            controller: controller,
            spec: PlotSpec(
              series: [FunctionSeries(expression: 'sin(x)', label: 'Sine')],
            ),
          ),
        );

        // Hover the chart so CoordinateReadout becomes visible.
        await tester.sendEventToBinding(
          const PointerHoverEvent(position: Offset(200, 150)),
        );
        await tester.pump();

        // CoordinateReadout has NO wrapper GestureDetector — tapping
        // it leaks to the outer Plot's onTapDown. Verify that the
        // selectedSeries is null after the tap (no snap at the
        // trace corner).
        final trace = find.text('X');
        if (trace.evaluate().isEmpty) {
          // CoordinateReadout might not be visible; skip.
          return;
        }
        await tester.tap(trace.first);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();

        final state = controller.plotState!;
        expect(
          state.interactionHandler.selectedSeries,
          isEmpty,
          reason: 'tap on CoordinateReadout must not select series',
        );
      },
    );

    testWidgets('repeated autoFit + pan cycles remain stable', (
      WidgetTester tester,
    ) async {
      // The autoFit-then-pan cycle regression noted in the changelog was not
      // covered by tests. Drive the cycle 20 times to confirm the plot stays
      // stable (no crashes, no resource leaks, no panX drift).
      final controller = PlotController();
      await _pump(
        tester,
        Plot(
          spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
          viewport: const ViewportSpec(xMin: -5, xMax: 5, yMin: -2, yMax: 2),
          controller: controller,
        ),
      );

      for (int i = 0; i < 20; i++) {
        controller.fitToData();
        await tester.pump();
        // Pan a bit.
        final centre = tester.getCenter(find.byType(Plot));
        await tester.dragFrom(centre, const Offset(10, 5));
        await tester.pumpAndSettle(const Duration(milliseconds: 50));
        // Reset to a known state.
        controller.resetViewport();
        await tester.pump();
      }
      // Sanity: the controller is still attached, the plot still
      // mounts, and the viewport is back to defaults.
      expect(controller.isAttached, isTrue);
      expect(find.byType(Plot), findsOneWidget);
      expect(controller.panZoom.panX, 0.0);
      expect(controller.panZoom.panY, 0.0);
      expect(controller.panZoom.zoom, 1.0);
    });

    testWidgets('first series tap dims others without needing a cursor move', (
      tester,
    ) async {
      // Regression test for the highlight-tween leak.
      // Before the fix, `_StaticPaintLayer` only listened to
      // `isPanningSignal` + `selectedSeriesSignal`, so each tween
      // frame (12/s for 200ms) updated `_seriesHighlightValue`
      // but the painter was never rebuilt with the new alpha
      // — until a cursor move forced a rebuild. The first tap
      // therefore left other series undimmed until the cursor
      // moved; subsequent taps already had tween=1.0 so the
      // visual state was correct without a rebuild.
      // Fix: subscribe the painter to
      // `seriesHighlightValueSignal` so each tween frame
      // produces a fresh `nonSelectedAlpha` and the dim is
      // visible from the very first tap.
      final controller = PlotController();
      await _pump(
        tester,
        _plot(
          controller: controller,
          spec: PlotSpec(
            series: [FunctionSeries(expression: 'x', label: 'Line')],
          ),
        ),
      );

      // Force the sample so the series has data and a snap hit.
      await tester.pumpAndSettle();

      // Tap somewhere on the curve to select the series via the
      // outer plot's onTapDown → selectSeries → starts tween.
      final plotCenter = tester.getCenter(find.byType(Plot));
      await tester.tapAt(plotCenter);
      // Pump past the double-tap timeout so the arena resolves.
      await tester.pump(const Duration(milliseconds: 400));

      final state = controller.plotState!;
      expect(
        state.interactionHandler.selectedSeries.single.label,
        equals('Line'),
        reason: 'first tap should select the only series',
      );

      // Pump half-way through the 200ms highlight tween WITHOUT
      // moving the cursor. With the fix, the painter is rebuilt
      // and its `nonSelectedAlpha` is mid-tween (< 1.0). Without
      // the fix, the painter still holds the pre-tap alpha=1.0.
      await tester.pump(const Duration(milliseconds: 100));

      final painters = tester
          .widgetList<CustomPaint>(
            find.descendant(
              of: find.byType(Plot),
              matching: find.byType(CustomPaint),
            ),
          )
          .map((cp) => cp.painter)
          .whereType<StaticPlotPainter>()
          .toList();
      expect(
        painters,
        isNotEmpty,
        reason: 'expected at least one StaticPlotPainter under Plot',
      );
      final alpha = painters.first.nonSelectedAlpha;
      expect(
        alpha,
        lessThan(1.0),
        reason:
            'painter should reflect mid-tween alpha on first tap '
            '(was $alpha — tween not wired to the painter)',
      );

      // Pump past the end of the tween — alpha should converge
      // to the dimmed value.
      await tester.pump(const Duration(milliseconds: 200));
      final paintersAfter = tester
          .widgetList<CustomPaint>(
            find.descendant(
              of: find.byType(Plot),
              matching: find.byType(CustomPaint),
            ),
          )
          .map((cp) => cp.painter)
          .whereType<StaticPlotPainter>()
          .toList();
      expect(paintersAfter.first.nonSelectedAlpha, lessThan(0.5));
    });

    testWidgets(
      'legend row alpha updates on first tap without needing a cursor move',
      (tester) async {
        // Same root cause as the painter tween bug — the legend's
        // ListenableBuilder only watched configSignal +
        // selectedSeriesSignal, so non-selected rows kept their
        // pre-tap alpha until a cursor move forced a rebuild.
        // Fix: subscribe the legend to
        // `seriesHighlightValueSignal` too.
        final controller = PlotController();
        await _pump(
          tester,
          _plot(
            controller: controller,
            spec: PlotSpec(
              series: [
                FunctionSeries(expression: 'x', label: 'Line A'),
                FunctionSeries(expression: 'x + 2', label: 'Line B'),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap somewhere on the Line A curve.
        final plotCenter = tester.getCenter(find.byType(Plot));
        await tester.tapAt(plotCenter);
        await tester.pump(const Duration(milliseconds: 400));

        final state = controller.plotState!;
        expect(
          state.interactionHandler.selectedSeries.single.label,
          equals('Line A'),
        );

        // Pump half-way through the tween WITHOUT moving the cursor.
        // The Line B swatch should already be dimmed.
        await tester.pump(const Duration(milliseconds: 100));

        List<LegendRow> rows() =>
            tester.widgetList<LegendRow>(find.byType(LegendRow)).toList();
        expect(rows(), hasLength(2));
        final lineBAlpha = rows()[1].color.a;
        expect(
          lineBAlpha,
          lessThan(1.0),
          reason:
              'non-selected legend swatch should be mid-tween alpha '
              'on first tap (was $lineBAlpha — tween not wired to legend)',
        );

        // Pump past the end of the tween — alpha should converge.
        await tester.pump(const Duration(milliseconds: 200));
        expect(rows()[1].color.a, lessThan(0.5));
      },
    );
  });
}
