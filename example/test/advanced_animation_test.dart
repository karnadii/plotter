import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import 'package:plotter_example/pages/advanced_animation_page.dart';

void main() {
  testWidgets('advanced animation page builds and swaps all six scenes', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: AdvancedAnimationPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.text('Advanced Animations'), findsOneWidget);
    expect(find.byType(Plot), findsOneWidget);
    expect(find.text('2 clocks'), findsOneWidget);

    final scenes = [
      'Fourier epicycles',
      'Spirograph',
      'String-art envelope',
      "Kepler's orbit",
      'Rolling cycloid',
      'Shape morph',
    ];
    for (final scene in scenes) {
      await tester.tap(find.widgetWithText(ChoiceChip, scene));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(Plot), findsOneWidget, reason: '$scene lost its Plot');
      expect(find.text('2 clocks'), findsOneWidget);
      if (scene == 'Shape morph') {
        final plot = tester.widget<Plot>(find.byType(Plot));
        final curves = plot.spec.series.whereType<ParametricSeries>().toList();
        expect(curves, hasLength(3));
        // Dashed reference guides remain stationary (`t` only, no `spin`).
        expect(curves[0].xExpressions.single, isNot(contains('spin')));
        expect(curves[0].yExpressions.single, isNot(contains('spin')));
        expect(curves[1].xExpressions.single, isNot(contains('spin')));
        expect(curves[1].yExpressions.single, isNot(contains('spin')));
        // Morphed curve uses the 2D rotation parameters `cs`/`ss` and `morph`.
        expect(curves[2].xExpressions.single, contains('morph'));
        expect(curves[2].xExpressions.single, contains('cs'));
        expect(curves[2].xExpressions.single, contains('ss'));
      }
    }

    // The transport toggles every clock owned by the page.
    await tester.tap(find.byIcon(Icons.pause_circle_filled));
    await tester.pump();
    expect(find.text('Play all clocks'), findsOneWidget);
  });
}
