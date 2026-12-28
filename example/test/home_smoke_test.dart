import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:plotter_example/catalog.dart';
import 'package:plotter_example/main.dart';

void main() {
  test('all 36 demos have unique titles and destinations', () {
    final demos = [
      playground,
      for (final group in Category.values) ...group.demos,
    ];
    expect(demos, hasLength(36));
    expect(demos.map((demo) => demo.title).toSet(), hasLength(36));
    expect(demos.map((demo) => demo.page.runtimeType).toSet(), hasLength(36));
  });

  testWidgets('each gallery entry opens its own demo', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const PlotDemoApp());
    await tester.pumpAndSettle();

    Future<void> open(Demo demo, String label) async {
      final entry = find.text(label);
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      // Some pages animate continuously.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.byType(demo.page.runtimeType), findsOneWidget, reason: label);
      expect(tester.takeException(), isNull, reason: label);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
    }

    await open(playground, 'Open playground');
    for (final category in Category.values) {
      await tester.tap(find.widgetWithText(ChoiceChip, category.label));
      await tester.pumpAndSettle();
      expect(find.text(category.heading), findsOneWidget);
      for (final demo in category.demos) {
        await open(demo, demo.title);
      }
    }
  });
}
