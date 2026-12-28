import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  testWidgets('tapping near a POI keeps the plot paintable', (tester) async {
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
              yMin: -1,
              yMax: 1,
            ),
            interaction: const PlotInteraction(
              poiVisibility: PoiVisibility.always,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 150));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.byType(Plot), findsOneWidget);
  });
}
