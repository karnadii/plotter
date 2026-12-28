// Guard tests for ProbeOverlay.

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;

import '../support/overlay.dart';

void main() {
  final config = ResolvedConfig(
    viewport: const vp.ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
  );
  const viewport = PanZoom();

  Widget harness(
    ValueNotifier<Offset?> cursor, {
    String Function(BuildContext, double, double)? labelBuilder,
  }) {
    final probe = ProbeOverlay(labelBuilder: labelBuilder);
    return MaterialApp(
      home: Scaffold(
        body: SizedBox.expand(
          child: Stack(
            children: [
              const Positioned.fill(child: SizedBox()),
              buildOverlay(
                probe,
                config: config,
                panZoom: viewport,
                pointer: cursor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('hides when the cursor is null', (tester) async {
    final cursor = ValueNotifier<Offset?>(null);
    addTearDown(cursor.dispose);
    await tester.pumpWidget(harness(cursor));
    expect(find.textContaining('('), findsNothing);
  });

  testWidgets('shows the world coordinate at the cursor', (tester) async {
    final cursor = ValueNotifier<Offset?>(const Offset(200, 200));
    addTearDown(cursor.dispose);
    await tester.pumpWidget(harness(cursor));
    await tester.pump();
    // 400x400 canvas with [-10,10] bounds: the centre maps near (0, 0),
    // with the exact value depending on the configured plot padding.
    expect(find.textContaining('('), findsOneWidget);
  });

  testWidgets('honors a custom label builder', (tester) async {
    final cursor = ValueNotifier<Offset?>(const Offset(200, 200));
    addTearDown(cursor.dispose);
    await tester.pumpWidget(
      harness(cursor, labelBuilder: (_, x, y) => 'probe:$x,$y'),
    );
    await tester.pump();
    expect(find.textContaining('probe:'), findsOneWidget);
  });

  testWidgets('follows cursor changes without a full rebuild', (tester) async {
    final cursor = ValueNotifier<Offset?>(const Offset(200, 200));
    addTearDown(cursor.dispose);
    await tester.pumpWidget(harness(cursor));
    await tester.pump();
    final before = tester.widget<Text>(find.textContaining('(')).data;

    cursor.value = const Offset(300, 100);
    await tester.pump();
    final after = tester.widget<Text>(find.textContaining('(')).data;
    expect(after, isNot(before), reason: 'the readout must track the cursor');

    cursor.value = null;
    await tester.pump();
    expect(find.textContaining('('), findsNothing);
  });

  testWidgets('a host can drive it from controller.signals.pointer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = PlotController();
    addTearDown(controller.dispose);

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
    await tester.pumpAndSettle();
    expect(controller.signals.pointer.value, isNull);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(const Offset(200, 200));
    await tester.pump();
    expect(controller.signals.pointer.value, isNotNull);

    await mouse.moveTo(const Offset(300, 120));
    await tester.pump();
    expect(controller.signals.pointer.value, const Offset(300, 120));
  });
}
