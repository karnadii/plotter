import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  for (final size in [
    const ui.Size(0, 0),
    const ui.Size(1, 1),
    const ui.Size(8, 8),
  ]) {
    testWidgets('plot paints on ${size.width}x${size.height}', (tester) async {
      await tester.binding.setSurfaceSize(size);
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
