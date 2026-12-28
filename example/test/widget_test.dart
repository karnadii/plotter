// Smoke test for the plotter example app (all desktop platforms).

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:plotter_example/main.dart';

void main() {
  testWidgets('example app builds without throwing', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const PlotDemoApp());
    await tester.pump();

    expect(find.byType(PlotDemoApp), findsOneWidget);
  });
}
