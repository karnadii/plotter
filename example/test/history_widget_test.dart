import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  testWidgets('rapid undo/redo keeps the plot paintable', (tester) async {
    await tester.binding.setSurfaceSize(const ui.Size(400, 300));
    final controller = PlotController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Plot(
            spec: PlotSpec(
              series: [FunctionSeries(expression: 'sin(x)', label: 'sin(x)')],
            ),
            viewport: const ViewportSpec(
              xMin: -10,
              xMax: 10,
              yMin: -1,
              yMax: 1,
            ),
            controller: controller,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (var i = 0; i < 10; i++) {
      controller.undo();
      controller.redo();
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(Plot), findsOneWidget);
  });
}
