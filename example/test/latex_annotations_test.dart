import 'package:material_ui/material_ui.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter_example/pages/latex_annotations_page.dart';

void main() {
  testWidgets('every formula is drawn, with and without its halo', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: LatexAnnotationsPage()));
    await tester.pumpAndSettle();

    // Four annotations, one text series and two legend rows.
    const formulas = 7;
    expect(find.byType(Math), findsNWidgets(2 * formulas));
    expect(find.byType(SelectableText), findsNothing);
    for (final math in tester.widgetList<Math>(find.byType(Math))) {
      expect(math.parseError, isNull);
    }

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.byType(Math), findsNWidgets(formulas));
    expect(tester.takeException(), isNull);
  });
}
