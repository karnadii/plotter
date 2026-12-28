import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  testWidgets('adversarial initial viewport still paints', (tester) async {
    await tester.binding.setSurfaceSize(const ui.Size(400, 300));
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
              yMin: -5,
              yMax: 5,
            ),
            initialPanZoom: const PanZoom(
              zoom: 2,
              panX: double.infinity,
              panY: double.nan,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.byType(Plot), findsOneWidget);
  });
}
