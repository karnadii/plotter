import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import 'dart:async';
import 'dart:math' as math;

void main() {
  group('plot sampling contract', () {
    testWidgets('resamples when only scale configuration changes', (
      tester,
    ) async {
      final sampler = _RecordingSampler();

      Widget build(ScaleSpec scale) {
        return MaterialApp(
          home: SizedBox(
            width: 400,
            height: 300,
            child: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              scale: scale,
              sampler: sampler,
            ),
          ),
        );
      }

      await tester.pumpWidget(build(const ScaleSpec()));
      await tester.pump();
      expect(sampler.requests, hasLength(1));

      await tester.pumpWidget(build(ScaleSpec.logX));
      await tester.pump();

      expect(sampler.requests, hasLength(2));
      expect(sampler.requests.last.config.scale, ScaleSpec.logX);
    });

    testWidgets('does not commit a frame for another request revision', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 300,
            child: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              sampler: const _MismatchedSampler(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('plot-sampling-indicator')), findsOne);
    });

    testWidgets('StaticPlot rejects a mismatched frame revision', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 300,
            child: StaticPlot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              sampler: const _MismatchedSampler(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('plot-sampling-indicator')), findsOne);
    });

    testWidgets('Plot resamples when right-Y configuration changes', (
      tester,
    ) async {
      final sampler = _RecordingSampler();
      Widget build(SecondaryAxisSpec? rightYAxis) => MaterialApp(
        home: SizedBox(
          width: 400,
          height: 300,
          child: Plot(
            spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
            rightYAxis: rightYAxis,
            sampler: sampler,
          ),
        ),
      );

      await tester.pumpWidget(build(null));
      await tester.pump();
      await tester.pumpWidget(
        build(const SecondaryAxisSpec(yMin: -2, yMax: 2)),
      );
      await tester.pump();

      expect(sampler.requests, hasLength(2));
      expect(sampler.requests.last.config.rightYAxis, isNotNull);
    });

    testWidgets('StaticPlot forwards parameters to its sampler', (
      tester,
    ) async {
      final sampler = _RecordingSampler();
      const parameters = PlotParameters({'a': 2.0});

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 300,
            child: StaticPlot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'a*x')]),
              parameters: parameters,
              sampler: sampler,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(sampler.requests.single.parameters, parameters);
    });

    testWidgets('StaticPlot resamples only when parameters change', (
      tester,
    ) async {
      final sampler = _RecordingSampler();
      Widget build(PlotParameters parameters) => MaterialApp(
        home: SizedBox(
          width: 400,
          height: 300,
          child: StaticPlot(
            spec: PlotSpec(series: [FunctionSeries(expression: 'a*x')]),
            parameters: parameters,
            sampler: sampler,
          ),
        ),
      );

      const first = PlotParameters({'a': 2.0});
      await tester.pumpWidget(build(first));
      await tester.pump();
      await tester.pumpWidget(build(first));
      await tester.pump();
      expect(sampler.requests, hasLength(1));

      await tester.pumpWidget(build(const PlotParameters({'a': 3.0})));
      await tester.pump();
      expect(sampler.requests, hasLength(2));
    });

    testWidgets('async parameter changes keep one active and one latest', (
      tester,
    ) async {
      final sampler = _DeferredSampler();
      Widget build(double parameter) => MaterialApp(
        home: SizedBox(
          width: 400,
          height: 300,
          child: Plot(
            spec: PlotSpec(series: [FunctionSeries(expression: 'a*x')]),
            parameters: PlotParameters({'a': parameter}),
            sampler: sampler,
          ),
        ),
      );

      await tester.pumpWidget(build(1));
      await tester.pump();
      await tester.pumpWidget(build(2));
      await tester.pump();
      await tester.pumpWidget(build(3));
      await tester.pump();

      expect(sampler.requests, hasLength(1));
      expect(sampler.maxActive, 1);

      sampler.complete(0);
      await tester.pump();

      expect(sampler.requests, hasLength(2));
      expect(sampler.requests.last.parameters['a'], 3);
      expect(sampler.maxActive, 1);

      sampler.complete(1);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('plot-sampling-indicator')),
        findsNothing,
      );
    });

    testWidgets('Plot resamples when a Listenable sampler invalidates', (
      tester,
    ) async {
      final sampler = _NotifyingSampler();

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 300,
            child: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              sampler: sampler,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(sampler.requests, hasLength(1));

      sampler.invalidate();
      await tester.pump();

      expect(sampler.requests, hasLength(2));
    });

    testWidgets('StaticPlot resamples when a Listenable sampler invalidates', (
      tester,
    ) async {
      final sampler = _NotifyingSampler();

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 300,
            child: StaticPlot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              sampler: sampler,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(sampler.requests, hasLength(1));

      sampler.invalidate();
      await tester.pump();

      expect(sampler.requests, hasLength(2));
    });

    testWidgets('parameter motion uses interactive then settled sampling', (
      tester,
    ) async {
      final sampler = _RecordingSampler();

      Widget build(double parameter) => MaterialApp(
        home: SizedBox(
          width: 400,
          height: 300,
          child: Plot(
            spec: PlotSpec(series: [FunctionSeries(expression: 'a*x')]),
            parameters: PlotParameters({'a': parameter}),
            sampler: sampler,
          ),
        ),
      );

      await tester.pumpWidget(build(1));
      await tester.pump();
      expect(sampler.requests.single.phase, PlotSamplingPhase.settled);

      await tester.pumpWidget(build(2));
      await tester.pump();
      expect(sampler.requests.last.phase, PlotSamplingPhase.interactive);

      await tester.pump(const Duration(milliseconds: 119));
      expect(sampler.requests.last.phase, PlotSamplingPhase.interactive);

      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      expect(sampler.requests.last.phase, PlotSamplingPhase.settled);
      expect(sampler.requests.last.parameters['a'], 2);
    });

    test('PlotController disposes its owned notifiers', () {
      final controller = PlotController();
      final parameters = controller.parametersNotifier;

      controller.dispose();

      expect(
        () => parameters.value = const PlotParameters({'a': 1.0}),
        throwsFlutterError,
      );
      expect(() => controller.addListener(() {}), throwsFlutterError);
    });

    testWidgets('controller disposal detaches the mounted Plot', (
      tester,
    ) async {
      final controller = PlotController();
      var notifications = 0;
      controller.addListener(() => notifications++);
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 300,
            child: Plot(
              controller: controller,
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              sampler: _RecordingSampler(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(controller.isAttached, isTrue);

      controller.dispose();

      expect(controller.isAttached, isFalse);
      expect(notifications, greaterThanOrEqualTo(2));
    });

    test(
      'sync and async parametric geometry retain identical segments',
      () async {
        final ctx = PlotRenderContext(
          ResolvedConfig(
            viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
          ),
          const PanZoom(),
          const Size(320, 240),
        );
        final series = ParametricSeries(
          xExpression: 't',
          yExpression: 't',
          tMin: '0',
          tMax: '2',
          domainPredicate: 't < 1',
        );

        BatchEvaluationResult evaluate(String expression, List<double> values) {
          if (expression == 't < 1') {
            return BatchEvaluationSuccess(
              values.map((value) => value < 1 ? 1.0 : 0.0).toList(),
            );
          }
          if (expression == 't') return BatchEvaluationSuccess(values);
          if (expression == '0') return const BatchEvaluationSuccess([0]);
          if (expression == '2') return const BatchEvaluationSuccess([2]);
          return const BatchEvaluationFailure(
            PlotFrameDiagnostic(
              cause: PlotFrameFailureCause.engineFault,
              message: 'unexpected expression',
            ),
          );
        }

        final sync = BatchSampling.sampleParametricSync(
          ctx: ctx,
          series: series,
          sampleCount: 32,
          evalBatch: evaluate,
        );
        final async = await BatchSampling.sampleParametricAsync(
          ctx: ctx,
          series: series,
          sampleCount: 32,
          evalBatch: (expression, values) async => evaluate(expression, values),
        );

        expect(async.curve.segmentStarts, sync.curve.segmentStarts);
        expect(async.curve.points.length, sync.curve.points.length);
        for (var i = 0; i < sync.curve.points.length; i++) {
          expect(async.curve.points[i].x, sync.curve.points[i].x);
          expect(async.curve.points[i].y, sync.curve.points[i].y);
          expect(async.curve.points[i].valid, sync.curve.points[i].valid);
        }
        expect(async.diagnostic, isNull);
      },
    );

    test(
      'interactive async parametric sampling refines high-curvature paths',
      () async {
        final ctx = PlotRenderContext(
          ResolvedConfig(
            viewport: const ViewportSpec(
              xMin: -1.2,
              xMax: 1.2,
              yMin: -1.2,
              yMax: 1.2,
            ),
          ),
          const PanZoom(),
          const Size(320, 240),
        );
        final series = ParametricSeries(
          xExpression: 'sin(3*t)',
          yExpression: 'sin(4*t)',
          tMin: '0',
          tMax: '${2 * math.pi}',
        );

        final sample = await BatchSampling.sampleParametricAsync(
          ctx: ctx,
          series: series,
          sampleCount: 32,
          evalBatch: (expression, values) async {
            if (expression == '0') {
              return const BatchEvaluationSuccess([0]);
            }
            if (expression == '${2 * math.pi}') {
              return BatchEvaluationSuccess([2 * math.pi]);
            }
            final result = values
                .map(
                  (t) => expression == 'sin(3*t)'
                      ? math.sin(3 * t)
                      : math.sin(4 * t),
                )
                .toList(growable: false);
            return BatchEvaluationSuccess(result);
          },
        );

        expect(
          sample.curve.points.length,
          greaterThan(33),
          reason:
              'interactive samples must allocate dense anchored geometry '
              'instead of stretching a fixed point budget over the sweep',
        );
      },
    );

    test(
      'progressive parametric sampling keeps previously drawn vertices fixed',
      () async {
        final ctx = PlotRenderContext(
          ResolvedConfig(
            viewport: const ViewportSpec(xMin: 0, xMax: 7, yMin: 0, yMax: 7),
          ),
          const PanZoom(),
          const Size(420, 300),
        );
        final series = ParametricSeries(
          xExpression: 't',
          yExpression: 't',
          tMin: '0',
          tMax: 'T_MAX',
        );

        Future<BatchCurveResult> sample(double tMax) =>
            BatchSampling.sampleParametricAsync(
              ctx: ctx,
              series: series,
              sampleCount: 32,
              evalBatch: (expression, values) async {
                if (expression == '0') {
                  return const BatchEvaluationSuccess([0]);
                }
                if (expression == 'T_MAX') {
                  return BatchEvaluationSuccess([tMax]);
                }
                return BatchEvaluationSuccess(values);
              },
            );

        final half = (await sample(math.pi)).curve.points;
        final full = (await sample(2 * math.pi)).curve.points;

        expect(half.length, lessThan(full.length));
        for (var i = 0; i < half.length - 1; i++) {
          expect(half[i].x, closeTo(full[i].x, 1e-12));
          expect(half[i].y, closeTo(full[i].y, 1e-12));
        }
      },
    );

    test('interactive async function sampling preserves high-frequency animation curves', () async {
      final ctx = PlotRenderContext(
        ResolvedConfig(
          viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -2, yMax: 2),
        ),
        const PanZoom(),
        const Size(760, 400),
      );
      final sample = await BatchSampling.sampleFunctionAsync(
        ctx: ctx,
        series: FunctionSeries(expression: 'cos(2*T*x)'),
        parameters: const PlotParameters({'T': 6.283185}),
        sampleCount: 96,
        evalBatch: (expression, values) async => BatchEvaluationSuccess(
          values.map((x) => math.cos(2 * 6.283185 * x)).toList(growable: false),
        ),
      );

      final points = sample.curve.points.where((point) => point.valid).toList();
      expect(
        points.length,
        greaterThan(500),
        reason:
            'animated functions need a dense batch beyond the fixed '
            'interactive budget or they render as sharp polygons',
      );

      var longestSegment = 0.0;
      for (var i = 1; i < points.length; i++) {
        final dx = ctx.mapX(points[i].x) - ctx.mapX(points[i - 1].x);
        final dy = ctx.mapY(points[i].y) - ctx.mapY(points[i - 1].y);
        final length = math.sqrt(dx * dx + dy * dy);
        if (length > longestSegment) longestSegment = length;
      }
      expect(
        longestSegment,
        lessThan(35),
        reason:
            'no visible segment should span a sharp animated corner '
            '(points=${points.length})',
      );

      final sync = BatchSampling.sampleFunctionSync(
        ctx: ctx,
        series: FunctionSeries(expression: 'cos(2*T*x)'),
        parameters: const PlotParameters({'T': 6.283185}),
        sampleCount: 96,
        evalBatch: (expression, values) => BatchEvaluationSuccess(
          values.map((x) => math.cos(2 * 6.283185 * x)).toList(growable: false),
        ),
      );
      expect(
        sync.curve.points.where((point) => point.valid),
        hasLength(greaterThan(500)),
      );
    });

    test(
      'async function geometry applies domain predicates before painting',
      () async {
        final ctx = PlotRenderContext(
          ResolvedConfig(
            viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
          ),
          const PanZoom(),
          const Size(320, 240),
        );
        final sample = await BatchSampling.sampleFunctionAsync(
          ctx: ctx,
          series: FunctionSeries(expression: 'x', domainPredicate: 'x >= 0'),
          parameters: PlotParameters.empty,
          evalBatch: (expression, values) async {
            if (expression == 'x >= 0') {
              return BatchEvaluationSuccess(
                values.map((value) => value >= 0 ? 1.0 : 0.0).toList(),
              );
            }
            return BatchEvaluationSuccess(values);
          },
        );

        expect(sample.curve.points.every((point) => point.x >= 0), isTrue);
        expect(sample.curve.segmentStarts, isNotEmpty);
        expect(sample.diagnostic, isNull);
      },
    );

    test('sync and async function geometry are equivalent', () async {
      final ctx = PlotRenderContext(
        ResolvedConfig(
          viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
        ),
        const PanZoom(),
        const Size(320, 240),
      );
      final series = FunctionSeries(expression: 'x * x');

      BatchEvaluationResult evaluate(String expression, List<double> values) {
        return BatchEvaluationSuccess(
          values.map((value) => value * value).toList(),
        );
      }

      final sync = BatchSampling.sampleFunctionSync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalBatch: evaluate,
      );
      final async = await BatchSampling.sampleFunctionAsync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalBatch: (expression, values) async => evaluate(expression, values),
      );

      _expectEquivalent(async.curve, sync.curve);
      expect(async.diagnostic, isNull);
    });

    test('equivalence retains logarithmic coordinate transforms', () async {
      final ctx = PlotRenderContext(
        ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 1,
            xMax: 100,
            yMin: 1,
            yMax: 10000,
          ),
          scale: const ScaleSpec(
            xScale: ScaleType.logarithmic,
            yScale: ScaleType.logarithmic,
          ),
        ),
        const PanZoom(),
        const Size(320, 240),
      );
      final series = FunctionSeries(expression: 'x * x');

      BatchEvaluationResult evaluate(String expression, List<double> values) =>
          BatchEvaluationSuccess(values.map((value) => value * value).toList());

      final sync = BatchSampling.sampleFunctionSync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalBatch: evaluate,
      );
      final async = await BatchSampling.sampleFunctionAsync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalBatch: (expression, values) async => evaluate(expression, values),
      );

      _expectEquivalent(async.curve, sync.curve);
    });

    test('equivalence retains discontinuity segment boundaries', () async {
      final ctx = PlotRenderContext(
        ResolvedConfig(
          viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -10, yMax: 10),
        ),
        const PanZoom(),
        const Size(320, 240),
      );
      final series = FunctionSeries(expression: '1 / x');

      BatchEvaluationResult evaluate(String expression, List<double> values) =>
          BatchEvaluationSuccess(
            values
                .map((value) => value == 0 ? double.infinity : 1 / value)
                .toList(),
          );

      final sync = BatchSampling.sampleFunctionSync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalBatch: evaluate,
      );
      final async = await BatchSampling.sampleFunctionAsync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalBatch: (expression, values) async => evaluate(expression, values),
      );

      _expectEquivalent(async.curve, sync.curve);
      expect(sync.curve.segmentStarts.length, greaterThan(1));
    });

    test(
      'equivalence retains right-Y mapped geometry and diagnostics',
      () async {
        final ctx = PlotRenderContext(
          ResolvedConfig(
            viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
            rightYAxis: const SecondaryAxisSpec(yMin: -20, yMax: 20),
          ),
          const PanZoom(),
          const Size(320, 240),
        );
        final series = FunctionSeries(expression: 'x', yAxis: YAxisSide.right);

        BatchEvaluationResult evaluate(
          String expression,
          List<double> values,
        ) => BatchEvaluationPartial(
          values,
          const PlotFrameDiagnostic(
            cause: PlotFrameFailureCause.engineFault,
            message: 'recoverable batch fault',
          ),
        );

        final sync = BatchSampling.sampleFunctionSync(
          ctx: ctx,
          series: series,
          parameters: PlotParameters.empty,
          evalBatch: evaluate,
        );
        final async = await BatchSampling.sampleFunctionAsync(
          ctx: ctx,
          series: series,
          parameters: PlotParameters.empty,
          evalBatch: (expression, values) async => evaluate(expression, values),
        );

        _expectEquivalent(async.curve, sync.curve);
        expect(async.diagnostic, sync.diagnostic);
        expect(async.curve.points.any((point) => point.valid), isTrue);
      },
    );

    test(
      'sync and async polar geometry retain every point and segment',
      () async {
        final ctx = PlotRenderContext(
          ResolvedConfig(
            viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
          ),
          const PanZoom(),
          const Size(320, 240),
        );
        final series = PolarSeries(
          rExpression: '1',
          thetaMin: '0',
          thetaMax: '6.283185307179586',
          domainPredicate: 'theta < pi',
        );

        BatchEvaluationResult evaluate(String expression, List<double> values) {
          if (expression == 'theta < pi') {
            return BatchEvaluationSuccess(
              values
                  .map((value) => value < 3.141592653589793 ? 1.0 : 0.0)
                  .toList(),
            );
          }
          return BatchEvaluationSuccess(List<double>.filled(values.length, 1));
        }

        final sync = BatchSampling.samplePolarSync(
          ctx: ctx,
          series: series,
          evalBatch: evaluate,
        );
        final async = await BatchSampling.samplePolarAsync(
          ctx: ctx,
          series: series,
          evalBatch: (expression, values) async => evaluate(expression, values),
        );

        _expectEquivalent(async.curve, sync.curve);
        expect(async.curve.segmentStarts, isNotEmpty);
        expect(async.diagnostic, isNull);
      },
    );

    test('samplePolar scales interactive sample points proportionally to multi-revolution theta ranges', () async {
      final ctx = PlotRenderContext(
        ResolvedConfig(
          viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
        ),
        const PanZoom(),
        const Size(320, 240),
      );

      final singleRev = PolarSeries.family(
        rExpressions: const ['sin(theta)'],
        thetaMin: '0',
        thetaMax: '6.283185307179586',
      );
      final multiRev = PolarSeries.family(
        rExpressions: const ['sin(5/6*theta)'],
        thetaMin: '0',
        thetaMax: '37.69911184307752', // 12 * pi: the fake evaluator below
        // returns 1 for any expression, so bounds must be literals here.
      );

      int sampleCountFor(PolarSeries s, int requestedCount) {
        int count = 0;
        BatchSampling.samplePolarSync(
          ctx: ctx,
          series: s,
          sampleCount: requestedCount,
          evalBatch: (expression, values) {
            count = values.length;
            return BatchEvaluationSuccess(
              List<double>.filled(values.length, 1),
            );
          },
        );
        return count;
      }

      final count1 = sampleCountFor(singleRev, 100);
      final count6 = sampleCountFor(multiRev, 100);

      expect(count1, 101);
      expect(
        count6,
        201,
        reason:
            '6 revolutions should cap at 2× interactive count to stay '
            'within the sync fast-lane frame budget',
      );
    });
  });
}

void _expectEquivalent(SampledCurve actual, SampledCurve expected) {
  expect(actual.segmentStarts, expected.segmentStarts);
  expect(actual.points, hasLength(expected.points.length));
  for (var i = 0; i < expected.points.length; i++) {
    expect(actual.points[i].x, expected.points[i].x);
    expect(actual.points[i].y, expected.points[i].y);
    expect(actual.points[i].valid, expected.points[i].valid);
  }
}

class _RecordingSampler implements PlotSampler {
  final requests = <PlotSampleRequest>[];

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    requests.add(request);
    return SynchronousFuture(
      PlotFrame(series: const [], revision: request.revision),
    );
  }
}

class _MismatchedSampler implements PlotSampler {
  const _MismatchedSampler();

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    return SynchronousFuture(
      PlotFrame(series: const [], revision: request.revision + 1),
    );
  }
}

class _DeferredSampler implements PlotSampler {
  final requests = <PlotSampleRequest>[];
  final completers = <Completer<PlotFrame>>[];
  var active = 0;
  var maxActive = 0;

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    requests.add(request);
    active++;
    if (active > maxActive) maxActive = active;
    final completer = Completer<PlotFrame>();
    completers.add(completer);
    return completer.future;
  }

  void complete(int index) {
    final request = requests[index];
    active--;
    completers[index].complete(
      PlotFrame(series: const [], revision: request.revision),
    );
  }
}

class _NotifyingSampler extends ChangeNotifier implements PlotSampler {
  final requests = <PlotSampleRequest>[];

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    requests.add(request);
    return SynchronousFuture(
      PlotFrame(series: const [], revision: request.revision),
    );
  }

  void invalidate() => notifyListeners();
}
