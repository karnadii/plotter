import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/interaction_handler.dart';

/// Bracket keys step through sampled POIs, while Tab stays
/// with focus traversal (see the existing guard).
void main() {
  testWidgets('bracket keys cycle sampled POIs forward and back', (
    tester,
  ) async {
    final controller = PlotController();
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 400,
          height: 300,
          child: Plot(
            spec: PlotSpec(
              series: [
                FunctionSeries(
                  expression: 'x^2 - 1',
                  style: const SeriesStyle(showPois: true),
                ),
              ],
            ),
            interaction: const PlotInteraction(enableKeyboard: true),
            viewport: const ViewportSpec(xMin: -3, xMax: 3, yMin: -2, yMax: 3),
            controller: controller,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final state = controller.plotState!;
    final handler = state.interactionHandler;
    const size = Size(400, 300);
    KeyEventResult press(LogicalKeyboardKey key) => handler.onKeyEvent(
      KeyDownEvent(
        logicalKey: key,
        physicalKey: PhysicalKeyboardKey.keyA,
        timeStamp: Duration.zero,
      ),
      size,
    );

    press(LogicalKeyboardKey.bracketRight);
    await tester.pump();
    final first = handler.activePoi;
    expect(first, isNotNull, reason: '`]` must select the first POI');

    press(LogicalKeyboardKey.bracketRight);
    await tester.pump();
    final second = handler.activePoi;
    expect(second, isNotNull);
    expect(second, isNot(first), reason: 'next POI must differ');

    press(LogicalKeyboardKey.bracketLeft);
    await tester.pump();
    expect(handler.activePoi, first, reason: '`[` must step back');

    // Tab is deliberately NOT handled here, so focus traversal still works.
    expect(
      press(LogicalKeyboardKey.tab),
      KeyEventResult.ignored,
      reason: 'Tab must propagate to focus traversal',
    );

    controller.dispose();
  });

  testWidgets('points that are never shown are left out', (tester) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    Future<PoiHit?> next(PoiVisibility visibility, {bool? showPois}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Plot(
            controller: controller,
            spec: PlotSpec(
              series: [
                FunctionSeries(
                  expression: 'x^2 - 1',
                  style: SeriesStyle(showPois: showPois),
                ),
              ],
            ),
            interaction: PlotInteraction(poiVisibility: visibility),
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller
        ..clearPoiSelection()
        ..requestKeyboardFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);
      await tester.pump();
      return controller.activePoi;
    }

    expect(await next(PoiVisibility.onSelected), isNotNull);
    expect(await next(PoiVisibility.none), isNull);
    expect(await next(PoiVisibility.always, showPois: false), isNull);
  });
}
