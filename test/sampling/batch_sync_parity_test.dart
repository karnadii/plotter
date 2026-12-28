import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Batch and sync lanes agree on degenerate ranges and
/// expression-valued clips.
PlotRenderContext _ctx() {
  const viewport = vp.ViewportSpec(
    xMin: -5,
    xMax: 5,
    yMin: -5,
    yMax: 5,
    lockAspectRatio: false,
  );
  final config = ResolvedConfig().copyWith(viewport: viewport);
  return PlotRenderContext(config, const PanZoom(), const Size(400, 400));
}

BatchEvaluationResult _eval(
  MathParser parser,
  Map<String, double> params,
  String expression,
  List<double> xs,
) => BatchEvaluationSuccess(parser.evaluateMany(expression, xs, params));

void main() {
  group('Batch/sync lane parity', () {
    test(
      'batch polar with non-finite bounds returns empty + rangeDegenerate',
      () async {
        final parser = MathParser();
        final ctx = _ctx();
        // Infinite bounds pass the PolarSeries ctor check (0 < inf) but
        // must still sample to an empty frame, matching the sync lane's
        // degenerate-range guard. (NaN is rejected by the ctor assert in
        // debug builds; infinity exercises the same guard path.)
        final series = PolarSeries.family(
          rExpressions: const ['1'],
          thetaMin: '0',
          thetaMax: '${double.infinity}',
        );
        BatchEvaluationResult syncEval(String e, List<double> xs) =>
            _eval(parser, const {}, e, xs);
        final sync = BatchSampling.samplePolarSync(
          ctx: ctx,
          series: series,
          evalBatch: syncEval,
        );
        expect(sync.curve.points, isEmpty);
        expect(sync.diagnostic?.cause, PlotFrameFailureCause.rangeDegenerate);

        final async = await BatchSampling.samplePolarAsync(
          ctx: ctx,
          series: series,
          evalBatch: (e, xs) async => _eval(parser, const {}, e, xs),
        );
        expect(async.curve.points, isEmpty);
        expect(async.diagnostic?.cause, PlotFrameFailureCause.rangeDegenerate);
      },
    );

    test('batch function honors expression xMin like the sync lane', () async {
      final parser = MathParser();
      final ctx = _ctx();
      const params = {'a': 2.0};
      final series = FunctionSeries(expression: 'x', xMin: 'a');

      // Sync lane (expression evaluation) clips at x >= 2.
      final syncCurve = CurveSampling.sampleFunction(
        ctx,
        series,
        parser,
        const PlotParameters(params),
        holder: CurveCacheHolder(),
      );
      final syncXs = [
        for (final p in syncCurve.points)
          if (p.valid) p.x,
      ];
      expect(syncXs, isNotEmpty);
      expect(syncXs.every((x) => x >= 2.0), isTrue);

      // Batch lanes must agree; before the fix tryParse('a') failed and
      // the clip silently became -inf (unclipped).
      BatchEvaluationResult syncEval(String e, List<double> xs) =>
          _eval(parser, params, e, xs);
      final batchSync = BatchSampling.sampleFunctionSync(
        ctx: ctx,
        series: series,
        parameters: const PlotParameters(params),
        evalBatch: syncEval,
      );
      final batchXs = [
        for (final p in batchSync.curve.points)
          if (p.valid) p.x,
      ];
      expect(batchXs, isNotEmpty);
      expect(batchXs.every((x) => x >= 2.0), isTrue);

      final batchAsync = await BatchSampling.sampleFunctionAsync(
        ctx: ctx,
        series: series,
        parameters: const PlotParameters(params),
        evalBatch: (e, xs) async => _eval(parser, params, e, xs),
      );
      final asyncXs = [
        for (final p in batchAsync.curve.points)
          if (p.valid) p.x,
      ];
      expect(asyncXs, isNotEmpty);
      expect(asyncXs.every((x) => x >= 2.0), isTrue);
    });
  });
}
