import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  testWidgets('custom palette covers more series than it has colors', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const ui.Size(400, 300));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Plot(
            spec: PlotSpec(
              series: [
                for (var i = 0; i < 6; i++)
                  FunctionSeries(expression: 'sin(${i + 1}*x)', label: 's$i'),
              ],
            ),
            viewport: const ViewportSpec(
              xMin: -10,
              xMax: 10,
              yMin: -1,
              yMax: 1,
            ),
            theme: PlotTheme(seriesColors: const [Colors.red, Colors.green]),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.byType(Plot), findsOneWidget);
  });
}
