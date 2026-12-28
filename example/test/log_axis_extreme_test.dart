import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  testWidgets('log axis across many decades still paints', (tester) async {
    await tester.binding.setSurfaceSize(const ui.Size(400, 300));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Plot(
            spec: PlotSpec(
              series: [FunctionSeries(expression: 'x^2', label: 'x^2')],
            ),
            viewport: const ViewportSpec(
              xMin: 1e-12,
              xMax: 1e12,
              yMin: 1e-12,
              yMax: 1e12,
            ),
            scale: const ScaleSpec(
              xScale: ScaleType.logarithmic,
              yScale: ScaleType.logarithmic,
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
