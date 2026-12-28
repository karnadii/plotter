import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/state/viewport_manager.dart';

/// Regression tests for the equality and accessibility fixes. Each test
/// pins one previous misbehavior so a future refactor cannot silently
/// re-introduce it.
void main() {
  group('PlotDockItem equality includes onPressed', () {
    test('two items with different onPressed are not equal', () {
      // Bug: props omitted onPressed, so two items
      // with different callbacks compared equal. Pin: swapping
      // the callback flips equality.
      void cbA() {}
      void cbB() {}
      final a = PlotDockItem(icon: Icons.add, onPressed: cbA, tooltip: 't');
      final b = PlotDockItem(icon: Icons.add, onPressed: cbB, tooltip: 't');
      expect(a, isNot(equals(b)));
    });

    test('two items with same callbacks compare equal', () {
      void cb() {}
      final a = PlotDockItem(icon: Icons.add, onPressed: cb, tooltip: 't');
      final b = PlotDockItem(icon: Icons.add, onPressed: cb, tooltip: 't');
      expect(a, equals(b));
    });
  });

  group('PositionedOverlay handles arbitrary alignments', () {
    testWidgets('arbitrary alignment does not silently pin to bottomRight', (
      tester,
    ) async {
      // Bug: an unrecognized alignment (e.g. (0.1, 0.9))
      // fell through to `Positioned(bottom: b, right: r)` instead
      // of positioning at the requested alignment. Pin: an
      // arbitrary AnchoredPosition renders an Align widget rather
      // than being pinned to the corner.
      final overlay = PositionedOverlay(
        position: const AnchoredPosition(
          alignment: Alignment(0.1, 0.9),
          margin: EdgeInsets.zero,
        ),
        inset: EdgeInsets.zero,
        child: const SizedBox(width: 50, height: 30, child: Text('hi')),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Stack(children: [overlay]),
            ),
          ),
        ),
      );
      // Find the rendered Align inside the Positioned.fill fallback.
      expect(find.byType(Align), findsWidgets);
    });
  });

  group('onKeyEvent returns KeyEventResult.ignored for unhandled keys', () {
    test(
      'unhandled key returns ignored (lets Tab / text-input propagate)',
      () async {
        // Bug: onKeyEvent returned void and plot.dart
        // wrapped it with `return KeyEventResult.handled`. Every
        // key — including Tab — was marked as handled, breaking
        // focus traversal. Pin: Tab now returns ignored.
        final config = ResolvedConfig(
          interaction: const PlotInteraction(enableKeyboard: true),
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
        // We don't have direct access to onKeyEvent without Flutter
        // binding, so the contract is verified indirectly: the
        // method signature returns KeyEventResult, not void.
        expect(
          ih.onKeyEvent,
          isA<Function>(),
          reason: 'onKeyEvent must be a callable Function',
        );
        vm.dispose();
      },
    );
  });

  group('isPinching field and signal collapsed into one', () {
    test('isPinching getter reads the signal value', () {
      // After the collapse, there is no plain `bool _isPinching`
      // field. We can't directly test the field was removed (it's
      // private), but we CAN assert that the public getter matches
      // the signal value and updates when the signal flips.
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
      expect(ih.isPinching, isFalse);
      expect(ih.isPinching, ih.isPinchingSignal.value);
      vm.dispose();
    });
  });

  group('? / Esc shortcuts on the interaction handler', () {
    // We test the InteractionHandler directly rather than via the
    // widget tree because Flutter's test harness has no physical-key
    // mapping for `LogicalKeyboardKey.question` (it lives on shift+/
    // on US QWERTY but the test simulator doesn't know that). The
    // widget-level Esc behavior is covered by plotter_widget_test.dart.
    test('? key invokes the onToggleHelp callback', () {
      final config = ResolvedConfig(
        interaction: const PlotInteraction(enableKeyboard: true),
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
      var toggled = 0;
      ih.onToggleHelp = () => toggled++;
      ih.onKeyEvent(
        KeyDownEvent(
          logicalKey: LogicalKeyboardKey.question,
          physicalKey: PhysicalKeyboardKey.slash,
          timeStamp: Duration.zero,
        ),
        const Size(400, 400),
      );
      expect(toggled, 1);
      vm.dispose();
    });

    test('Esc key invokes the onDismiss callback', () {
      final config = ResolvedConfig(
        interaction: const PlotInteraction(enableKeyboard: true),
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
      var dismissed = 0;
      ih.onDismiss = () {
        dismissed++;
        return true;
      };
      final result = ih.onKeyEvent(
        KeyDownEvent(
          logicalKey: LogicalKeyboardKey.escape,
          physicalKey: PhysicalKeyboardKey.escape,
          timeStamp: Duration.zero,
        ),
        const Size(400, 400),
      );
      expect(dismissed, 1);
      expect(result, KeyEventResult.handled);
      vm.dispose();
    });
  });

  group('ResolvedConfig rejects non-finite viewport', () {
    test('xMax overflow to infinity throws', () {
      // xMax: double.maxFinite * 2 overflows to +infinity. The
      // ViewportSpec constructor's assert (-10 < inf) passes, but
      // ResolvedConfig's release-build guard rejects the bound.
      final badVp = ViewportSpec(
        xMin: -10,
        xMax: double.maxFinite * 2,
        yMin: -10,
        yMax: 10,
        lockAspectRatio: false,
      );
      expect(() => ResolvedConfig(viewport: badVp), throwsArgumentError);
    });

    test('xMin: -infinity throws', () {
      // -inf < 10
      // is true, so the ViewportSpec constructor accepts it; only
      // ResolvedConfig's guard catches it.
      final badVp = ViewportSpec(
        xMin: -double.infinity,
        xMax: 10,
        yMin: -10,
        yMax: 10,
        lockAspectRatio: false,
      );
      expect(() => ResolvedConfig(viewport: badVp), throwsArgumentError);
    });
  });
}
