import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  testWidgets('extreme finite viewport and tiny explicit step still paint', (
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
              yMin: -10,
              yMax: 10,
              lockAspectRatio: false,
            ),
            xAxis: const AxisStyle(step: 1e-308),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.byType(Plot), findsOneWidget);
  });
}
