// A curve that cannot be drawn because its expression is invalid reports it
// on the frame instead of coming back "complete" and blank.

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

Future<PlotFrame> _sample(
  List<PlotSeries> series, {
  ExpressionParser? parser,
}) => SyncExpressionSampler(parser: parser).sample(
  PlotSampleRequest(
    spec: PlotSpec(series: series),
    config: ResolvedConfig(),
    panZoom: const PanZoom(),
    size: const ui.Size(300, 200),
    revision: 1,
  ),
);

void main() {
  group('expressionInvalid diagnostic', () {
    test('an unparseable function is reported with its expression', () async {
      final frame = await _sample([FunctionSeries(expression: 'sin(x')]);
      expect(frame.diagnostic, isNotNull);
      expect(frame.diagnostic!.cause, PlotFrameFailureCause.expressionInvalid);
      expect(frame.diagnostic!.message, contains('sin(x'));
      expect(frame.status, PlotSampleStatus.error);
    });

    test(
      'one bad expression in a list is named; the rest still draw',
      () async {
        final frame = await _sample([
          FunctionSeries.family(expressions: ['x', 'cos(', 'x^2']),
        ]);
        expect(
          frame.diagnostic!.cause,
          PlotFrameFailureCause.expressionInvalid,
        );
        expect(frame.diagnostic!.message, contains('cos('));
        expect(frame.status, PlotSampleStatus.partial);
        final drawn = frame.series.whereType<SampledCurveSeries>().where(
          (s) => s.curve.points.any((p) => p.valid),
        );
        expect(drawn, hasLength(2));
      },
    );

    test('an empty expression is reported', () async {
      final frame = await _sample([FunctionSeries(expression: '  ')]);
      expect(frame.diagnostic?.cause, PlotFrameFailureCause.expressionInvalid);
    });

    test('parametric and polar expressions are covered', () async {
      final parametric = await _sample([
        ParametricSeries.family(
          xExpressions: const ['cos(t'],
          yExpressions: const ['sin(t)'],
          tMin: '0',
          tMax: '6.28',
        ),
      ]);
      expect(
        parametric.diagnostic?.cause,
        PlotFrameFailureCause.expressionInvalid,
      );
      final polar = await _sample([
        PolarSeries.family(rExpressions: const ['1 +* theta']),
      ]);
      expect(polar.diagnostic?.cause, PlotFrameFailureCause.expressionInvalid);
    });

    test('a valid expression that is empty here stays silent', () async {
      // sqrt(x) has no real values in a window that is entirely negative.
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [FunctionSeries(expression: 'sqrt(x)')]),
          config: ResolvedConfig(
            viewport: const ViewportSpec(xMin: -9, xMax: -1, yMin: -1, yMax: 1),
          ),
          panZoom: const PanZoom(),
          size: const ui.Size(300, 200),
          revision: 1,
        ),
      );
      expect(
        frame.diagnostic?.cause,
        isNot(PlotFrameFailureCause.expressionInvalid),
      );
    });

    test('a working expression never raises it', () async {
      final frame = await _sample([
        FunctionSeries(expression: 'sin(x)'),
        FunctionSeries(expression: 'x^2'),
      ]);
      expect(frame.diagnostic, isNull);
      expect(frame.status, PlotSampleStatus.complete);
    });
  });

  group('PlotController.diagnostic', () {
    Widget host(PlotController c, String expression) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 300,
          height: 200,
          child: Plot(
            spec: PlotSpec(series: [FunctionSeries(expression: expression)]),
            controller: c,
          ),
        ),
      ),
    );

    testWidgets('is valid before attach and starts empty', (tester) async {
      final controller = PlotController();
      addTearDown(controller.dispose);
      expect(controller.diagnostic, isNull);
    });

    testWidgets('reports a bad expression and clears when it is fixed', (
      tester,
    ) async {
      final controller = PlotController();
      addTearDown(controller.dispose);
      final seen = <PlotFrameFailureCause?>[];
      controller.signals.diagnostic.addListener(
        () => seen.add(controller.diagnostic?.cause),
      );

      await tester.pumpWidget(host(controller, 'sin(x'));
      await tester.pumpAndSettle();
      expect(
        controller.diagnostic?.cause,
        PlotFrameFailureCause.expressionInvalid,
      );
      expect(controller.diagnostic?.message, contains('sin(x'));

      await tester.pumpWidget(host(controller, 'sin(x)'));
      await tester.pumpAndSettle();
      expect(controller.diagnostic, isNull);
      // One notification per change, never per frame.
      expect(seen, [PlotFrameFailureCause.expressionInvalid, null]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('survives the controller being disposed first', (tester) async {
      final controller = PlotController();
      await tester.pumpWidget(host(controller, 'sin(x'));
      controller.dispose();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
