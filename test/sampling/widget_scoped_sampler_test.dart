// Plots that do not declare a sampler must not share one process-wide
// sampler (and with it the curve caches and previous-frame retention list).
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

PlotSpec _spec() => PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]);

Widget _twoPlots({
  required PlotController a,
  required PlotController b,
  PlotSampler? sampler,
}) => MaterialApp(
  home: Scaffold(
    body: Column(
      children: [
        SizedBox(
          width: 400,
          height: 300,
          child: Plot(spec: _spec(), sampler: sampler, controller: a),
        ),
        SizedBox(
          width: 400,
          height: 300,
          child: Plot(spec: _spec(), sampler: sampler, controller: b),
        ),
      ],
    ),
  ),
);

SampledCurve _curve(PlotController c) =>
    (c.plotState!.frame!.series.single as SampledCurveSeries).curve;

void main() {
  testWidgets('default plots own their sampler (caches are per plot)', (
    tester,
  ) async {
    final a = PlotController();
    final b = PlotController();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await tester.pumpWidget(_twoPlots(a: a, b: b));
    await tester.pump(const Duration(milliseconds: 300));

    expect(a.plotState!.frame, isNotNull);
    expect(b.plotState!.frame, isNotNull);
    expect(
      identical(_curve(a), _curve(b)),
      isFalse,
      reason: 'two default plots must not share one curve cache',
    );
  });

  testWidgets('an explicit sampler is still shared on purpose', (tester) async {
    final a = PlotController();
    final b = PlotController();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    final shared = SyncExpressionSampler();
    await tester.pumpWidget(_twoPlots(a: a, b: b, sampler: shared));
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      identical(_curve(a), _curve(b)),
      isTrue,
      reason: 'a host-provided sampler keeps its host-chosen sharing',
    );
  });

  testWidgets('a default plot keeps its own cache across rebuilds', (
    tester,
  ) async {
    final a = PlotController();
    final b = PlotController();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await tester.pumpWidget(_twoPlots(a: a, b: b));
    await tester.pump(const Duration(milliseconds: 300));
    final before = _curve(a);

    // Rebuild with equal inputs: the owned sampler must survive and serve the
    // same cached curve (a swapped sampler would resample).
    await tester.pumpWidget(_twoPlots(a: a, b: b));
    await tester.pump(const Duration(milliseconds: 300));
    expect(identical(_curve(a), before), isTrue);
  });
}
