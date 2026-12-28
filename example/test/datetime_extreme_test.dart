import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  testWidgets('date-time axis with extreme bounds still paints', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const ui.Size(400, 300));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Plot(
            spec: PlotSpec(
              series: [FunctionSeries(expression: 'sin(x)', label: 'sin(x)')],
            ),
            viewport: const ViewportSpec(
              xMin: -1e308,
              xMax: 1e308,
              yMin: -1,
              yMax: 1,
              lockAspectRatio: false,
            ),
            scale: const ScaleSpec(xAxisType: AxisType.dateTime),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.byType(Plot), findsOneWidget);
  });
}
