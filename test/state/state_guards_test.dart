import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';
import 'package:plotter/src/state/viewport_manager.dart';

/// Guard tests for the state layer.
///
/// Each group pins one item so a future refactor cannot silently
/// re-introduce the misbehavior:
/// * Keyboard arrow verbs and zoomIn/zoomOut record history via
///   the animatePanZoom-completion hook; programmatic mutatePanZoom stays
///   transient; undo/redo completions never record.
/// * onSelectionEnd reports whether it zoomed; onScaleEnd
///   propagates that so sub-threshold rects report unchanged.
/// * A snap-drag whose target series leaves the frame mid-gesture
///   falls back to the nearest series instead of sticking to stale state.
/// * Deferred gestures emit no Plot rebuilds while the gesture is
///   in flight; the painter still repaints via panZoomSignal.
/// * Swapping the controller yields a fresh signals aggregate.
PlotFrame _frameFor(
  List<PlotSeries> series,
  ResolvedConfig config,
  PanZoom panZoom,
  Size size,
) {
  final ctx = PlotRenderContext(config, panZoom, size);
  final parser = MathParser();
  final holder = CurveCacheHolder();
  return PlotFrame(
    revision: 0,
    series: [
      for (final s in series)
        SampledCurveSeries(
          s,
          CurveSampling.sampleFunction(
            ctx,
            s as FunctionSeries,
            parser,
            PlotParameters.empty,
            holder: holder,
          ),
        ),
    ],
  );
}

ResolvedConfig _configWith({PlotInteraction? interaction}) {
  return ResolvedConfig(
    viewport: const ViewportSpec(
      xMin: -10,
      xMax: 10,
      yMin: -10,
      yMax: 10,
      lockAspectRatio: false,
    ),
    interaction: interaction ?? const PlotInteraction(enableSnapToCurve: true),
  );
}

Future<void> _pumpPlot(
  WidgetTester tester,
  PlotController controller, {
  PlotInteraction? interaction,
  PlotSampler? sampler,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 300,
          child: Plot(
            spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
            viewport: const ViewportSpec(
              xMin: -10,
              xMax: 10,
              yMin: -10,
              yMax: 10,
              lockAspectRatio: false,
            ),
            interaction: interaction,
            sampler: sampler,
            controller: controller,
          ),
        ),
      ),
    ),
  );
}

/// Counts [PlotSampler.sample] invocations so tests can observe
/// whether a Plot rebuild dispatched a resample.
class _CountingSampler implements PlotSampler {
  int calls = 0;

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) async {
    calls++;
    return PlotFrame(series: const [], revision: request.revision);
  }
}

void main() {
  group('Keyboard and zoom verbs record history', () {
    testWidgets('arrow-key pan records one history entry on completion', (
      tester,
    ) async {
      final controller = PlotController();
      await _pumpPlot(tester, controller);
      await tester.pump();
      expect(controller.history!.length, 1);

      controller.plotState!.interactionHandler.onKeyEvent(
        const KeyDownEvent(
          logicalKey: LogicalKeyboardKey.arrowRight,
          physicalKey: PhysicalKeyboardKey.arrowRight,
          timeStamp: Duration.zero,
        ),
        const Size(400, 300),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(controller.history!.length, 2);
      expect(controller.canUndo, isTrue);
      controller.dispose();
    });

    testWidgets('zoomIn records one history entry on completion', (
      tester,
    ) async {
      final controller = PlotController();
      await _pumpPlot(tester, controller);
      await tester.pump();
      expect(controller.history!.length, 1);

      controller.plotState!.zoomIn();
      await tester.pumpAndSettle();

      expect(controller.history!.length, 2);
      expect(controller.canUndo, isTrue);
      controller.dispose();
    });

    testWidgets('programmatic mutatePanZoom stays transient by design', (
      tester,
    ) async {
      // mutatePanZoom is explicitly undo-opt-out: callers that want
      // history use recordPanZoomHistory() instead. Pin: no record.
      final controller = PlotController();
      await _pumpPlot(tester, controller);
      await tester.pump();
      expect(controller.history!.length, 1);

      controller.plotState!.mutatePanZoom(
        (v) => v.copyWith(panX: v.panX + 1.0),
      );
      await tester.pump();

      expect(controller.history!.length, 1);
      expect(controller.canUndo, isFalse);
      controller.dispose();
    });

    testWidgets('undo/redo completions never record (redo survives)', (
      tester,
    ) async {
      final controller = PlotController();
      await _pumpPlot(tester, controller);
      await tester.pump();

      controller.plotState!.zoomIn();
      await tester.pumpAndSettle();
      expect(controller.history!.length, 2);

      controller.undo();
      await tester.pumpAndSettle();
      // Without suppression the completion hook would record the
      // undo target and clear the redo stack (record() always
      // clears redo). Pin: stack pops, redo survives.
      expect(controller.history!.length, 1);
      expect(controller.canRedo, isTrue);

      controller.redo();
      await tester.pumpAndSettle();
      expect(controller.history!.length, 2);
      expect(controller.canRedo, isFalse);
      controller.dispose();
    });
  });

  group('Selection end reports did-zoom', () {
    test('sub-threshold rect returns false and changes nothing', () {
      final vm = ViewportManager(config: _configWith());
      final handler = InteractionHandler.local(vm);
      const size = Size(400, 300);

      handler.onSelectionStart(const Offset(100, 100), size);
      handler.onSelectionUpdate(const Offset(105, 105));
      expect(handler.onSelectionEnd(), isFalse);
      expect(vm.panZoom, const PanZoom());

      handler.dispose();
      vm.dispose();
    });

    test('threshold-meeting rect returns true', () {
      final vm = ViewportManager(
        config: _configWith(
          interaction: const PlotInteraction(enableZoomToRect: true),
        ),
      );
      final handler = InteractionHandler.local(vm);
      const size = Size(400, 300);

      handler.onSelectionStart(const Offset(100, 75), size);
      handler.onSelectionUpdate(const Offset(300, 225));
      // animatePanZoom is a no-op without a ticker, but the did-zoom
      // decision (rect met the threshold) is still reported.
      expect(handler.onSelectionEnd(), isTrue);

      handler.dispose();
      vm.dispose();
    });

    test('onScaleEnd propagates a sub-threshold selection as unchanged', () {
      final vm = ViewportManager(
        config: _configWith(
          interaction: const PlotInteraction(enableZoomToRect: true),
        ),
      );
      final handler = InteractionHandler.local(vm);
      const size = Size(400, 300);

      handler.onSelectionStart(const Offset(100, 100), size);
      handler.onSelectionUpdate(const Offset(105, 105));
      expect(handler.isSelecting, isTrue);
      expect(handler.onScaleEnd(), isFalse);
      expect(handler.isSelecting, isFalse);

      handler.dispose();
      vm.dispose();
    });
  });

  group('Snap-drag falls back when the target leaves the frame', () {
    test('falls back to the nearest series in the new frame', () {
      final config = _configWith();
      final vm = ViewportManager(config: config);
      final handler = InteractionHandler.local(vm);
      const size = Size(400, 300);

      final seriesA = FunctionSeries(expression: 'x');
      final seriesB = FunctionSeries(expression: 'x + 1');
      final frameA = _frameFor([seriesA], config, vm.panZoom, size);

      final ctx = PlotRenderContext(config, vm.panZoom, size);
      final pos = Offset(ctx.mapX(2.0), ctx.mapY(2.0));
      handler.onHover(PointerHoverEvent(position: pos), size, frameA);
      expect(handler.snapResult, isNotNull);
      expect(handler.snapResult!.series, same(seriesA));

      handler.onPointerDown(PointerDownEvent(position: pos), size, frameA);
      expect(handler.isDraggingSnap, isTrue);

      // The spec changes mid-gesture: the new frame no longer
      // contains series A. The drag must re-point at the nearest
      // series (B) instead of sticking to the stale snap on A.
      final frameB = _frameFor([seriesB], config, vm.panZoom, size);
      handler.onScaleUpdate(
        ScaleUpdateDetails(localFocalPoint: pos),
        size,
        frameB,
      );
      expect(handler.snapResult, isNotNull);
      expect(handler.snapResult!.series, same(seriesB));

      handler.dispose();
      vm.dispose();
    });
  });

  group('Deferred gestures skip Plot rebuilds mid-gesture', () {
    testWidgets('no resample during updates, one at gesture end', (
      tester,
    ) async {
      final sampler = _CountingSampler();
      final controller = PlotController();
      await _pumpPlot(
        tester,
        controller,
        interaction: const PlotInteraction(deferSeriesUpdateDuringPan: true),
        sampler: sampler,
      );
      await tester.pump();
      await tester.pump();
      final base = sampler.calls;
      expect(base, greaterThan(0));

      var viewportEvents = 0;
      controller.plotState!.panZoomSignal.addListener(() => viewportEvents++);

      final center = tester.getCenter(find.byType(Plot));
      final gesture = await tester.startGesture(center);
      await gesture.moveBy(const Offset(50, 0));
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();

      // The painter repaints via panZoomSignal, so the Plot widget
      // itself must not rebuild (and therefore must not resample)
      // while the deferred gesture is in flight.
      expect(viewportEvents, greaterThan(0));
      expect(sampler.calls, base);

      await gesture.up();
      // Let the double-tap recognizer's tap-timeout timer expire so
      // the binding has no pending timers at teardown, then observe
      // the single gesture-end resample.
      await tester.pump(const Duration(milliseconds: 100));
      expect(sampler.calls, base + 1);
      controller.dispose();
    });
  });

  group('Controller swap yields a fresh signals aggregate', () {
    testWidgets('new controller signals are fresh, never retained', (
      tester,
    ) async {
      final a = PlotController();
      final b = PlotController();
      Future<void> pumpWith(PlotController c) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
                controller: c,
              ),
            ),
          ),
        ),
      );

      await pumpWith(a);
      final before = a.signals;
      await pumpWith(b);
      final after = b.signals;

      expect(identical(after, before), isFalse);
      // The new aggregate delegates to the NEW controller's owned
      // notifiers and the NEW state's handler notifiers — nothing is
      // carried over from the detached state.
      expect(identical(after.panZoom, b.panZoomNotifier), isTrue);
      expect(identical(after.panZoom, before.panZoom), isFalse);
      expect(identical(after.cursorSnap, before.cursorSnap), isFalse);
      a.dispose();
      b.dispose();
    });
  });
}
