import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  for (final opacity in [double.nan, double.infinity, -2.0, 5.0]) {
    testWidgets('series with opacity $opacity still paints', (tester) async {
      await tester.binding.setSurfaceSize(const ui.Size(400, 300));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(
                series: [
                  FunctionSeries(
                    expression: 'sin(x)',
                    label: 'sin(x)',
                    style: SeriesStyle(opacity: opacity),
                  ),
                ],
              ),
              viewport: const ViewportSpec(
                xMin: -10,
                xMax: 10,
                yMin: -1,
                yMax: 1,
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
}
