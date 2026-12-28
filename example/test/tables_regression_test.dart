import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import 'package:plotter_example/pages/tables_regression_page.dart';

void main() {
  testWidgets('tables and regression page builds and swaps every scenario', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: TablesRegressionPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.text('Tables & Regression'), findsOneWidget);
    expect(find.byType(Plot), findsOneWidget);

    for (final label in [
      'Regression',
      'Table',
      'Complex Plane',
      'Geometry',
      'Fill & Domain',
      'Dot Plot',
    ]) {
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(Plot), findsOneWidget);
    }
  });
}
