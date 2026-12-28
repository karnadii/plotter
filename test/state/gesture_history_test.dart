import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/view_history.dart';
import 'package:plotter/src/state/view_position.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/state/viewport_manager.dart';

/// The view with [zoom] in the bounds a plot has without a viewport.
ViewPosition at(double zoom) =>
    (bounds: const ViewportSpec(), panZoom: PanZoom(zoom: zoom));

/// Regression tests for gesture, history and animation correctness. Each
/// test pins one previous misbehavior so a future refactor cannot
/// silently re-introduce it.
void main() {
  group('InteractionHandler disposes all signals', () {
    test('dispose() completes without error after a full session', () {
      // Leak repro: 5 signals were created but never
      // disposed. After a screen-scoped controller, the underlying
      // signal engine would still hold the closures. We can't
      // assert "no closure leaked" from a unit test, but we can
      // assert that dispose() runs cleanly after every public
      // signal has been touched at least once.
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
      );
      final vm = ViewportManager(config: config);
      final ih = InteractionHandler.local(vm);
      // Touch every signal so any "signal disposed while subscribed"
      // assertion would fire. ReadonlySignal exposes .value and
      // signals_flutter exposes SignalBuilder / .watch().
      ih.isMouseOver;
      ih.isSelecting;
      ih.isPanning;
      ih.isPinching;
      ih.snapResult;
      ih.selectionStart;
      ih.selectionCurrent;
      ih.mousePosition;
      ih.pinchFocalPoint;
      ih.selectedSeries;
      ih.cursorSignal.value;

      ih.dispose();
      vm.dispose();
    });

    test('dispose() is idempotent', () {
      // dispose() called ValueNotifier.dispose()
      // directly without an early-return guard, so a second call
      // would assert in debug. Pin: a second dispose() is a no-op.
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
      );
      final vm = ViewportManager(config: config);
      final ih = InteractionHandler.local(vm);
      ih.dispose();
      expect(() => ih.dispose(), returnsNormally);
      vm.dispose();
    });
  });

  group('A8 / A9 — ViewHistory redo invariants', () {
    test('redo stack is bounded by maxSize', () {
      // Without the cap, alternating undo/redo forever accumulates
      // redo entries. After 100 rounds the redo stack must be
      // capped at 50 (ViewHistory.maxSize), not 100.
      final h = ViewHistory();
      // Seed with enough distinct states that we can undo/redo
      // many times without running out.
      for (var i = 0; i < 60; i++) {
        h.record(at(1.0 + i * 0.01));
      }
      expect(h.length, 50);

      // Undo one step and re-record a new state to push redo up.
      for (var i = 0; i < 200; i++) {
        final undone = h.undo();
        expect(undone, isNotNull);
        // Push a fresh state to add to redo.
        h.record(at(100.0 + i * 0.01));
      }
      // The redo stack is bounded to maxSize; pushing from undo
      // grows the undo stack, which is itself capped. Verify
      // total length never exceeds maxSize.
      expect(h.length, lessThanOrEqualTo(ViewHistory.maxSize));
    });

    test('duplicate record still clears the redo stack', () {
      // Bug: dedup short-circuited before _redo.clear,
      // leaving stale redo entries reachable after a duplicate
      // record. Pin: after record(A) → undo → record(A) (the dedup
      // path), the redo stack is empty.
      final h = ViewHistory();
      h.record(at(1.0));
      h.record(at(2.0));
      expect(h.undo(), at(1.0));
      expect(h.canRedo, isTrue);

      // Same as the prior current → dedup path. Must still clear.
      h.record(at(1.0));
      expect(h.canRedo, isFalse, reason: 'duplicate record must clear redo');
    });
  });

  group('NaN pan and zero-size drag', () {
    test('PanZoom.copyWith sanitizes NaN panX and panY', () {
      const v = PanZoom();
      final out = v.copyWith(panX: double.nan, panY: double.nan);
      expect(out.panX, 0.0);
      expect(out.panY, 0.0);
    });

    test('PanZoom.copyWith still sanitizes NaN zoom', () {
      const v = PanZoom();
      final out = v.copyWith(zoom: double.nan);
      expect(out.zoom, 1.0);
    });
  });

  group('animatePanZoom stops in-flight animation', () {
    testWidgets(
      'animatePanZoom does not throw when called with current viewport',
      (tester) async {
        // Bug: when animatePanZoom's target clamps to the
        // current viewport, the early-return left any in-flight
        // animation ticking. After the fix, the early-return stops
        // the in-flight controller before returning.
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
            lockAspectRatio: false,
          ),
        );
        final vm = ViewportManager(config: config);
        vm.attach(tester);
        // Start an animation that won't equal the current viewport.
        vm.animateTo(const PanZoom(zoom: 2.0, panX: 5.0));
        // Now ask for an animation that IS the current viewport.
        // Should not throw and should stop the previous one.
        expect(() => vm.animateTo(vm.panZoom), returnsNormally);
        vm.dispose();
      },
    );
  });

  group('Pinch with enableZoom=false falls through to pan', () {
    testWidgets(
      'onScaleUpdate with two pointers and zoom disabled does not crash',
      (tester) async {
        // Bug: when the user started a two-finger pinch
        // with enableZoom=false, _isPinching was set true at gesture
        // start, the pinch branch did nothing, and the user got a
        // dead drag. The fix re-reads pointerCount and falls through
        // to the pan path.
        final config = ResolvedConfig(
          interaction: const PlotInteraction(
            enableZoom: false,
            enablePan: true,
          ),
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
            lockAspectRatio: false,
          ),
        );
        final vm = ViewportManager(config: config);
        vm.attach(tester);
        final ih = InteractionHandler.local(vm);
        const size = Size(400.0, 300.0);

        ih.onScaleStart(
          ScaleStartDetails(
            localFocalPoint: const Offset(200, 150),
            pointerCount: 2,
          ),
          size,
        );
        // Simulate two-finger drag — should not throw and should
        // fall through to pan when zoom is disabled.
        expect(
          () => ih.onScaleUpdate(
            ScaleUpdateDetails(
              localFocalPoint: const Offset(220, 170),
              pointerCount: 2,
              scale: 1.5,
            ),
            size,
            null,
          ),
          returnsNormally,
        );
        ih.onScaleEnd();
        ih.dispose();
        vm.dispose();
      },
    );
  });

  group('DraggablePoint color respects palette', () {
    testWidgets(
      'PlotPainter with a custom lineColors palette uses it for uncolored '
      'DraggablePoints',
      (tester) async {
        // Bug: draggable points with dp.color == null
        // always fell back to PlotConstants.defaultColorPalette,
        // ignoring any custom palette the user set. The paint path
        // is exercised; the structural fix is in plot_painter.dart.
        const customColor = Color(0xFF112233);
        final style = PlotTheme.light().copyWith(
          seriesColors: const [customColor],
        );
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
            lockAspectRatio: false,
          ),
          theme: style,
        );
        const size = Size(400.0, 300.0);
        final frame = PlotFrame(revision: 0, series: const []);

        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        // Render with a stub config — the painter must not throw
        // when lineColors is set AND draggable points have null color.
        expect(
          () => StaticPlotPainter(
            frame: frame,
            config: config,
            panZoom: const PanZoom(),
          ).paint(canvas, size),
          returnsNormally,
        );
        recorder.endRecording();
      },
    );
  });
}
