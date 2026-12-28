import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import 'package:plotter_example/pages/custom_series_page.dart';

void main() {
  testWidgets('a host-defined series renders through its per-plot renderer', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: CustomSeriesPage()));
    await tester.pump();

    expect(find.text('Custom Series'), findsOneWidget);
    expect(find.byType(Plot), findsOneWidget);
    final plot = tester.widget<Plot>(find.byType(Plot));
    expect(
      plot.renderers.series[TriangleWaveSeries],
      isA<TriangleWaveRenderer>(),
    );
    // The renderer is per plot, not global state.
    expect(SeriesRendererRegistry.rendererFor(TriangleWaveSeries()), isNull);

    final slider = find.byType(Slider);
    expect(slider, findsOneWidget);
    await tester.tap(slider);
    await tester.pump();
    expect(find.byType(Plot), findsOneWidget);
  });
}
