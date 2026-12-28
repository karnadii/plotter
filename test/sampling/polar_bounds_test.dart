// Guard tests for expression-based polar angle bounds.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

PlotRenderContext _ctx() => PlotRenderContext(
  ResolvedConfig(
    viewport: const vp.ViewportSpec(
      xMin: -10,
      xMax: 10,
      yMin: -10,
      yMax: 10,
      lockAspectRatio: false,
    ),
  ),
  const PanZoom(),
  const Size(500, 500),
);

List<double> _thetas(SampledCurve curve) => [
  for (final p in curve.points)
    if (p.valid) p.x,
];

BatchEvaluationResult _eval(String expression, List<double> xs) {
  switch (expression) {
    case 'a':
      return BatchEvaluationSuccess(const [1]);
    case 'a + 3':
      return BatchEvaluationSuccess(const [4]);
    default:
      return BatchEvaluationSuccess(List<double>.filled(xs.length, 1));
  }
}

Future<BatchEvaluationResult> _evalAsync(
  String expression,
  List<double> xs,
) async => _eval(expression, xs);

void main() {
  group('PolarSeries expression domain bounds', () {
    test('sync lane resolves parameter-dependent theta bounds', () {
      final series = PolarSeries.family(
        rExpressions: const ['1'],
        thetaMin: 'a',
        thetaMax: 'a + 3',
      );
      final curve = CurveSampling.samplePolar(
        _ctx(),
        series,
        MathParser(),
        const PlotParameters({'a': 1.0}),
        holder: CurveCacheHolder(),
      );
      final thetas = _thetas(curve);
      expect(thetas, isNotEmpty);
      // Polar points carry projected x = cos(theta), not theta itself.
      expect(thetas.first, closeTo(math.cos(1), 0.05));
      expect(thetas.last, closeTo(math.cos(4), 0.05));
    });

    test('numeric literal bounds need no evaluator', () {
      final series = PolarSeries.family(
        rExpressions: const ['1'],
        thetaMin: '0',
        thetaMax: '1',
      );
      final curve = CurveSampling.samplePolar(
        _ctx(),
        series,
        MathParser(),
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      final thetas = _thetas(curve);
      expect(thetas.first, closeTo(1, 0.05));
      expect(thetas.last, closeTo(math.cos(1), 0.05));
    });

    test(
      'an unparseable bound leaves an empty curve, not a silent default',
      () {
        final series = PolarSeries.family(
          rExpressions: const ['1'],
          thetaMin: '0',
          thetaMax: 'not_a_number',
        );
        final curve = CurveSampling.samplePolar(
          _ctx(),
          series,
          MathParser(),
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );
        expect(_thetas(curve), isEmpty);
      },
    );

    test('batch lanes report rangeDegenerate for an unusable bound', () async {
      // A literal inverted range is rejected at construction; these are only
      // knowable at sample time: an expression that is not finite, or one that
      // evaluates to a value at or below thetaMin.
      for (final bad in ['not_a_number', 'below']) {
        final series = PolarSeries.family(
          rExpressions: const ['1'],
          thetaMin: '0',
          thetaMax: bad,
        );
        BatchEvaluationResult eval(String e, List<double> xs) =>
            BatchEvaluationSuccess(switch (e) {
              '1' => List<double>.filled(xs.length, 1),
              'below' => const [-1.0],
              _ => const [double.nan],
            });
        final sync = BatchSampling.samplePolarSync(
          ctx: _ctx(),
          series: series,
          evalBatch: eval,
        );
        final async = await BatchSampling.samplePolarAsync(
          ctx: _ctx(),
          series: series,
          evalBatch: (e, xs) async => eval(e, xs),
        );
        for (final r in [sync, async]) {
          expect(r.curve.points, isEmpty, reason: bad);
          expect(
            r.diagnostic?.cause,
            PlotFrameFailureCause.rangeDegenerate,
            reason: bad,
          );
        }
      }
    });

    test('a literal inverted range is rejected at construction', () {
      expect(
        () => PolarSeries.family(
          rExpressions: const ['1'],
          thetaMin: '1',
          thetaMax: '0',
        ),
        throwsArgumentError,
      );
    });

    test('batch sync and async lanes agree on expression bounds', () async {
      final series = PolarSeries.family(
        rExpressions: const ['1'],
        thetaMin: 'a',
        thetaMax: 'a + 3',
      );
      final ctx = _ctx();
      final sync = BatchSampling.samplePolarSync(
        ctx: ctx,
        series: series,
        evalBatch: _eval,
      ).curve.points;
      final async = (await BatchSampling.samplePolarAsync(
        ctx: ctx,
        series: series,
        evalBatch: _evalAsync,
      )).curve.points;

      expect(sync.length, async.length);
      final syncThetas = [
        for (final p in sync)
          if (p.valid) p.x,
      ];
      final asyncThetas = [
        for (final p in async)
          if (p.valid) p.x,
      ];
      expect(syncThetas.first, closeTo(math.cos(1), 0.05));
      expect(asyncThetas.first, closeTo(math.cos(1), 0.05));
      expect(syncThetas.last, closeTo(math.cos(4), 0.05));
      expect(asyncThetas.last, closeTo(math.cos(4), 0.05));
    });

    test('expression bounds participate in copyWith and props', () {
      final series = PolarSeries.family(
        rExpressions: const ['1'],
        thetaMin: 'a',
        thetaMax: 'b',
      );
      final copy = series.copyWith(thetaMin: 'c');
      expect(copy.thetaMin, 'c');
      expect(copy.thetaMax, 'b');
      expect(series.props, contains('a'));
    });
  });
}
