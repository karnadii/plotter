import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/control_dock.dart';

void main() {
  Widget app(SeriesTraceAnimation trace, {bool disableAnimations = false}) =>
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: disableAnimations),
            child: trace,
          ),
        ),
      );

  SeriesTraceAnimation trace({
    Duration duration = const Duration(seconds: 10),
    bool reverse = true,
    bool playing = true,
    PlotParameters parameters = PlotParameters.empty,
  }) => SeriesTraceAnimation(
    series: ParametricSeries(
      xExpression: 't',
      yExpression: 'k*t',
      label: 'line',
    ),
    tStart: 0,
    tEnd: 10,
    duration: duration,
    reverse: reverse,
    playing: playing,
    parameters: parameters.withValue('k', 2),
  );

  Plot plot(WidgetTester tester) => tester.widget<Plot>(find.byType(Plot));

  /// Where the moving end is.
  double end(WidgetTester tester) {
    final moving = plot(tester).spec.series.last as ParametricSeries;
    return plot(tester).parameters[moving.tMax]!;
  }

  Future<double> after(WidgetTester tester, int milliseconds) async {
    await tester.pump(Duration(milliseconds: milliseconds));
    return end(tester);
  }

  testWidgets('goes to the end of the curve and back', (tester) async {
    await tester.pumpWidget(app(trace()));
    expect(end(tester), 0);
    expect(await after(tester, 2500), closeTo(2.5, 1e-9));
    expect(await after(tester, 7500), closeTo(10, 1e-9));
    expect(await after(tester, 1000), closeTo(9, 1e-9));
  });

  testWidgets('starts again without reverse', (tester) async {
    await tester.pumpWidget(app(trace(reverse: false)));
    expect(await after(tester, 11000), closeTo(1, 1e-9));
  });

  testWidgets('lies on the whole curve and has one line in the legend', (
    tester,
  ) async {
    await tester.pumpWidget(app(trace()));
    final [whole as ParametricSeries, moving] = plot(tester).spec.series;
    expect(whole.tMax, '10.0');
    expect(whole.showInLegend, isFalse);
    expect(moving.showInLegend, isTrue);
    expect(find.text('line'), findsOneWidget);
    expect(plot(tester).parameters['k'], 2);
  });

  testWidgets('leaves the plot alone, so it keeps what the reader did', (
    tester,
  ) async {
    await tester.pumpWidget(app(trace()));
    await tester.pump(const Duration(seconds: 1));
    final spec = plot(tester).spec;
    final dock = tester.widget<ControlDock>(find.byType(ControlDock));
    dock.onZoomIn();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(plot(tester).spec, same(spec));
    expect(
      tester.widget<ControlDock>(find.byType(ControlDock)).panZoom.zoom,
      1.5,
    );
  });

  testWidgets('goes on at another speed', (tester) async {
    await tester.pumpWidget(app(trace()));
    expect(await after(tester, 1000), closeTo(1, 1e-9));
    await tester.pumpWidget(app(trace(duration: const Duration(seconds: 2))));
    await tester.pump();
    expect(await after(tester, 1000), closeTo(6, 1e-9));
  });

  testWidgets('can be stopped, and goes on from there', (tester) async {
    await tester.pumpWidget(app(trace()));
    expect(await after(tester, 3000), closeTo(3, 1e-9));
    await tester.pumpWidget(app(trace(playing: false)));
    expect(await after(tester, 3000), closeTo(3, 1e-9));
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(app(trace()));
    await tester.pump();
    expect(await after(tester, 1000), closeTo(4, 1e-9));
  });

  testWidgets('shows the whole curve at rest with less motion', (tester) async {
    await tester.pumpWidget(app(trace(), disableAnimations: true));
    expect(end(tester), 10);
    await tester.pumpAndSettle();
    expect(end(tester), 10);

    await tester.pumpWidget(app(trace()));
    await tester.pump();
    expect(await after(tester, 1000), isNot(10));
  });

  test('the end has to come after the start', () {
    expect(
      () => SeriesTraceAnimation(
        series: ParametricSeries(xExpression: 'cos(t)', yExpression: 'sin(t)'),
        tStart: 5,
        tEnd: 1,
      ),
      throwsAssertionError,
    );
  });
}
