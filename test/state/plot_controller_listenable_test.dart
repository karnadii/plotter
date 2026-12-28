import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/state/plot_controller.dart' show PlotState;

void main() {
  group('PlotController Listenable idiom', () {
    test(
      'extends ChangeNotifier and notifies on attach / detach / replace',
      () {
        final controller = PlotController();
        expect(controller, isA<ChangeNotifier>());
        expect(controller, isA<Listenable>());

        int notifications = 0;
        controller.addListener(() => notifications++);

        final stateA = _StubPlotState();
        controller.attach(stateA);
        expect(notifications, 1, reason: 'first attach must notify');

        controller.attach(stateA);
        expect(notifications, 1, reason: 'no-op attach must not notify');

        final stateB = _StubPlotState();
        controller.attach(stateB);
        expect(
          notifications,
          2,
          reason: 'replacing the bound state must notify exactly once',
        );

        controller.detach(stateA);
        expect(
          notifications,
          2,
          reason: 'detaching the wrong state is a no-op',
        );

        controller.detach(stateB);
        expect(notifications, 3, reason: 'detaching the bound state notifies');

        controller.detach(stateB);
        expect(notifications, 3, reason: 'no-op detach must not notify');
      },
    );

    test('removeListener stops notifications', () {
      final controller = PlotController();
      var count = 0;
      void onChange() => count++;

      controller.addListener(onChange);
      controller.attach(_StubPlotState());
      expect(count, 1);

      controller.removeListener(onChange);
      controller.detach(_StubPlotState());
      expect(count, 1, reason: 'listener was removed');
    });

    test('isAttached reflects the bound state', () {
      final controller = PlotController();
      expect(controller.isAttached, isFalse);

      final state = _StubPlotState();
      controller.attach(state);
      expect(controller.isAttached, isTrue);
      expect(controller.plotState, same(state));

      controller.detach(state);
      expect(controller.isAttached, isFalse);
      expect(controller.plotState, isNull);
    });

    test('signals are valid before any plot attaches', () {
      final controller = PlotController();
      addTearDown(controller.dispose);
      final signals = controller.signals;
      expect(signals.cursorSnap.value, isNull);
      expect(signals.activePoi.value, isNull);
      expect(signals.hoveredPoi.value, isNull);
      expect(signals.pinnedPois.value, isEmpty);
      expect(signals.pointer.value, isNull);
      expect(signals.selectedSeriesPosition.value, isNull);
      expect(signals.cursor.value, SystemMouseCursors.basic);
      expect(controller.panZoom, const PanZoom());
      expect(controller.cursorSnap, isNull);
      expect(controller.activePoi, isNull);
      expect(controller.signals, same(signals), reason: 'one stable instance');
    });

    test('signals mirror the attached plot and keep one identity', () {
      final controller = PlotController();
      addTearDown(controller.dispose);
      final signals = controller.signals;
      // A listener registered BEFORE attach must keep working.
      final seen = <Offset?>[];
      signals.pointer.addListener(() => seen.add(signals.pointer.value));

      final stateA = _StubPlotState();
      controller.attach(stateA);
      stateA.ih.pointer.value = const Offset(3, 4);
      expect(signals.pointer.value, const Offset(3, 4));
      expect(seen, [const Offset(3, 4)]);

      // Re-attach to another plot: same signals object, now following B only.
      final stateB = _StubPlotState();
      controller.attach(stateB);
      expect(controller.signals, same(signals));
      expect(signals.pointer.value, isNull, reason: 'B starts at rest');
      stateA.ih.pointer.value = const Offset(9, 9);
      expect(signals.pointer.value, isNull, reason: 'A is no longer followed');
      stateB.ih.pointer.value = const Offset(5, 6);
      expect(signals.pointer.value, const Offset(5, 6));
    });

    test('value getters agree with the signals', () {
      final controller = PlotController();
      addTearDown(controller.dispose);
      final state = _StubPlotState();
      controller.attach(state);
      expect(controller.signals.activePoi.value, same(controller.activePoi));
      expect(controller.signals.cursorSnap.value, same(controller.cursorSnap));
    });

    test('detach resets the signals to rest and stops mirroring', () {
      final controller = PlotController();
      addTearDown(controller.dispose);
      final state = _StubPlotState();
      controller.attach(state);
      state.ih.pointer.value = const Offset(1, 1);
      state.ih.cursorShape.value = SystemMouseCursors.grab;
      expect(controller.signals.cursor.value, SystemMouseCursors.grab);

      controller.detach(state);
      expect(controller.signals.pointer.value, isNull);
      expect(controller.signals.cursor.value, SystemMouseCursors.basic);
      state.ih.pointer.value = const Offset(2, 2);
      expect(controller.signals.pointer.value, isNull, reason: 'not mirrored');
    });

    test('dispose is idempotent', () {
      final controller = PlotController();
      controller.attach(_StubPlotState());
      controller.dispose();
      expect(
        () => controller.dispose(),
        returnsNormally,
        reason: 'second dispose must be a no-op',
      );
    });
  });
}

/// Stub [PlotState] that returns dummy values for every member.
/// Used to exercise the controller's [Listenable] plumbing without
/// spinning up a full `Plot` widget tree.
class _StubPlotState implements PlotState {
  final _StubInteractionHandler ih = _StubInteractionHandler();

  @override
  InteractionHandler get interactionHandler => ih;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    // Default any PlotState access to a benign value. The controller
    // tests only touch `attach` / `detach` / `isAttached`; we don't
    // need a real implementation behind the reference.
    if (invocation.memberName == #viewport) {
      return const PanZoom();
    }
    return null;
  }
}

/// Minimal [InteractionHandler] stand-in. The controller's
/// [PlotSignals] aggregate pulls 7 notifiers off the interaction
/// handler; this stub provides real notifiers for the two the
/// listenable test exercises (`snap` and `activePoi`) and
/// returns benign no-op listenables for the rest. The other
/// notifiers are never read by the tests in this file.
class _StubInteractionHandler implements InteractionHandler {
  final ValueNotifier<SnapResult?> snapN = ValueNotifier(null);
  final ValueNotifier<PoiHit?> selectedPoiN = ValueNotifier(null);
  final ValueNotifier<PoiHit?> hoveredPoiN = ValueNotifier(null);
  final ValueNotifier<List<PoiHit>> selectedPoisN = ValueNotifier(const []);
  final ValueNotifier<Offset?> selectedSeriesPositionN = ValueNotifier(null);
  final ValueNotifier<MouseCursor> cursorShape = ValueNotifier(
    SystemMouseCursors.basic,
  );
  final ValueNotifier<Offset?> pointer = ValueNotifier(null);

  @override
  ValueListenable<SnapResult?> get snapResultSignal => snapN;
  @override
  ValueListenable<PoiHit?> get selectedPoiSignal => selectedPoiN;
  @override
  ValueListenable<PoiHit?> get hoveredPoiSignal => hoveredPoiN;
  @override
  ValueListenable<List<PoiHit>> get selectedPoisSignal => selectedPoisN;
  @override
  ValueListenable<Offset?> get selectedSeriesPositionSignal =>
      selectedSeriesPositionN;
  @override
  ValueListenable<Offset?> get mousePositionSignal => pointer;
  @override
  ValueListenable<MouseCursor> get cursorSignal => cursorShape;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
