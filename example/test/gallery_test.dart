import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:plotter_example/main.dart';
import 'package:plotter_example/pages/playground_page.dart';

void main() {
  testWidgets('small gallery keeps search and theme usable', (tester) async {
    await tester.binding.setSurfaceSize(Size.zero);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const PlotDemoApp());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(const Size(200, 200));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Use light theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Use dark theme'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Use system theme'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'parser');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Custom Parser'),
      90,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Custom Parser'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search, category and reset work together', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const PlotDemoApp());
    await tester.pumpAndSettle();
    expect(find.text('Interactive Playground'), findsOneWidget);
    await tester.tap(find.text('Data').first);
    await tester.pumpAndSettle();
    expect(find.text('Histogram Series'), findsOneWidget);
    expect(find.text('Function Series'), findsNothing);
    await tester.enterText(find.byType(TextField), '  ReGReSSion  ');
    await tester.pumpAndSettle();
    expect(find.text('Tables & Regression'), findsOneWidget);
    expect(find.text('Histogram Series'), findsNothing);
    await tester.enterText(find.byType(TextField), 'polar');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('Interactive Playground'), findsOneWidget);
    expect(find.text('Function Series'), findsOneWidget);
  });

  testWidgets('phone playground opens each panel and preserves input', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: PlaygroundPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Toggle Expressions Panel'));
    await tester.pumpAndSettle();
    expect(find.text('Equations'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'cos(x)');
    await tester.tap(find.byTooltip('Toggle Options Panel'));
    await tester.pumpAndSettle();
    expect(find.text('Viewport Bounds'), findsOneWidget);
    await tester.tap(find.byTooltip('Toggle Expressions Panel'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      'cos(x)',
    );
    await tester.tap(find.text('View graph'));
    await tester.pumpAndSettle();
    expect(find.text('Equations'), findsNothing);
    expect(find.text('cos(x)'), findsOneWidget);
  });
}
