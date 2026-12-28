import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import 'package:plotter_example/pages/function_series_page.dart';

void main() {
  testWidgets('every preset chip on FunctionSeriesPage samples real curves', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: FunctionSeriesPage()));
    await tester.pumpAndSettle();

    final chips = find.byType(FilterChip);
    final chipCount = chips.evaluate().length;
    expect(chipCount, greaterThanOrEqualTo(6));

    for (var i = 0; i < chipCount; i++) {
      await tester.tap(chips.at(i));
      await tester.pumpAndSettle();

      final plot = tester.widget<Plot>(find.byType(Plot));
      final frame = plot.controller!.frame;
      expect(frame, isNotNull);
      expect(frame!.series, isNotEmpty);
      for (final sampled in frame.series.whereType<SampledCurveSeries>()) {
        expect(
          sampled.curve.points.any((p) => p.x.isFinite && p.y.isFinite),
          isTrue,
          reason:
              'Chip #$i (${sampled.source.label}) should evaluate to finite points',
        );
      }
    }
    expect(tester.takeException(), isNull);
  });
}
