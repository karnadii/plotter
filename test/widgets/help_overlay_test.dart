import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/help_overlay.dart';

void main() {
  Future<void> show(
    WidgetTester tester, {
    PlotInteraction interaction = const PlotInteraction(),
    bool showDraggablePoints = false,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: HelpOverlay(
          config: ResolvedConfig(interaction: interaction),
          onClose: () {},
          showDraggablePoints: showDraggablePoints,
        ),
      ),
    ),
  );

  const phones = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  testWidgets('a phone shows what fingers do', (tester) async {
    await show(tester);
    expect(find.text('Touch'), findsOneWidget);
    expect(find.text('Pinch'), findsOneWidget);
    expect(find.text('Double-tap'), findsOneWidget);
    for (final text in ['Mouse', 'Keyboard', 'Shift', 'Esc']) {
      expect(find.text(text), findsNothing, reason: text);
    }
  }, variant: phones);

  testWidgets('a tablet with a mouse shows both', (tester) async {
    await show(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 1));
    addTearDown(mouse.removePointer);
    await tester.pump();
    for (final text in ['Touch', 'Mouse', 'Keyboard']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  }, variant: phones);

  testWidgets('a tablet shows the keys when one opened it', (tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.slash);
    await show(tester);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.slash);
    expect(find.text('Keyboard'), findsOneWidget);
    expect(find.text('Mouse'), findsNothing);
  }, variant: phones);

  testWidgets('says how to select several where that is allowed', (
    tester,
  ) async {
    await show(tester);
    expect(find.text('Select more than one'), findsNothing);
    await show(
      tester,
      interaction: const PlotInteraction(enableMultiSelect: true),
    );
    expect(find.text('Select more than one'), findsOneWidget);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('a computer shows the mouse and the keys', (tester) async {
    await show(tester, showDraggablePoints: true);
    expect(find.text('Touch'), findsNothing);
    for (final text in [
      'Mouse',
      'Scroll',
      'Double-click',
      'Zoom to an area',
      'Drag the point',
      'Keyboard',
      'Undo',
      'Redo',
      '[',
      ']',
      'Esc',
      'Tab',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    expect(find.text('Ctrl'), isMac ? findsNothing : findsNWidgets(2));
    expect(find.text('⌘'), isMac ? findsNWidgets(2) : findsNothing);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('what the plot does not allow is left out', (tester) async {
    await show(
      tester,
      interaction: const PlotInteraction(
        enablePan: false,
        enableZoom: false,
        enableKeyboard: false,
      ),
    );
    expect(find.text('Select a curve or point'), findsOneWidget);
    for (final text in ['Move the view', 'Zoom in or out', 'Keyboard']) {
      expect(find.text(text), findsNothing, reason: text);
    }
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('the close button is large enough for a finger', (tester) async {
    await show(tester);
    final target = tester.getSize(
      find
          .ancestor(
            of: find.byIcon(Icons.close),
            matching: find.byType(GestureDetector),
          )
          .first,
    );
    expect(target.shortestSide, greaterThanOrEqualTo(40));
  });

  testWidgets('it lies on the overlays of the app too', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Plot(
          overlays: const [_CoverOverlay()],
          spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '?');
    await tester.pumpAndSettle();
    expect(find.byType(HelpOverlay), findsOneWidget);
    expect(find.text('Controls').hitTestable(), findsOneWidget);
    expect(find.byIcon(Icons.close).hitTestable(), findsOneWidget);
  });
}

/// An app's own card in the middle of the plot.
class _CoverOverlay extends PlotOverlay {
  const _CoverOverlay();

  @override
  Widget build(BuildContext context, PlotOverlayContext plot) => const Center(
    child: ColoredBox(
      color: Colors.red,
      child: SizedBox.square(dimension: 500),
    ),
  );
}
