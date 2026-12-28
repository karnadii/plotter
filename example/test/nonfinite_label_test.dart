import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  testWidgets('text series with non-finite substitutions still paints', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const ui.Size(400, 300));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Plot(
            spec: PlotSpec(
              series: [
                TextSeries(
                  text: r'a = ${a}',
                  position: PlotPoint('0', '0'),
                  substitutions: const {'a': double.infinity},
                ),
              ],
            ),
            viewport: const ViewportSpec(
              xMin: -10,
              xMax: 10,
              yMin: -10,
              yMax: 10,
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
