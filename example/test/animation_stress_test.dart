// Smoke test for the animation stress page: all three scenarios must build
// and swap without throwing, with the shared transport and per-track rows.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import 'package:plotter_example/pages/animation_stress_page.dart';

void main() {
  testWidgets('animation stress page builds and swaps all scenarios', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: AnimationStressPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.text('Animation Stress Test'), findsOneWidget);
    expect(find.byType(Plot), findsOneWidget);

    // Full Stress starts with four independent clocks.
    expect(find.text('petals'), findsOneWidget);
    expect(find.text('wave'), findsOneWidget);
    expect(find.text('spin'), findsOneWidget);
    expect(find.text('pulse'), findsOneWidget);
    expect(find.text('4 clocks'), findsOneWidget);

    // The global transport pauses and resumes every track.
    expect(find.text('Pause all tracks'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pause_circle_filled));
    await tester.pump();
    expect(find.text('Play all tracks'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.play_circle_filled));
    await tester.pump();
    expect(find.text('Pause all tracks'), findsOneWidget);

    for (final (label, clocks) in [
      ('Viewport Only', '2 clocks'),
      ('Transforms Only', '2 clocks'),
      ('Zoom Sweep', '2 clocks'),
      ('High Frequency', '2 clocks'),
      ('Discontinuity', '2 clocks'),
      ('Many Series', '2 clocks'),
      ('AutoFit', '2 clocks'),
      ('Rapid Scrub', '2 clocks'),
      ('Full Stress', '4 clocks'),
    ]) {
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(Plot), findsOneWidget);
      expect(find.text(clocks), findsOneWidget);
    }
  });
}
