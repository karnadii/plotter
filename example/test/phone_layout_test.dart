import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter_example/catalog.dart';

void main() {
  for (final demo in [
    playground,
    for (final category in Category.values) ...category.demos,
  ]) {
    testWidgets('phone ${demo.title}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(home: demo.page));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    });
  }
}
