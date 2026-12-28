import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import 'package:plotter_example/pages/shapes_fills_page.dart';

void main() {
  testWidgets('shapes and fills page builds and swaps all scenarios', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: ShapesFillsPage()));
    await tester.pump();

    expect(find.text('Shapes & Fills'), findsOneWidget);
    expect(find.byType(Plot), findsOneWidget);

    for (final label in ['Geometry', 'Frequency polygon', 'Area fill']) {
      await tester.tap(find.widgetWithText(ChoiceChip, label));
      await tester.pump();
      expect(find.byType(Plot), findsOneWidget, reason: '$label lost its Plot');
    }
  });
}
