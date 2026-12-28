import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;

/// Twin equivalence: every async/sync batch-lane pair must agree
/// point-for-point on identical input. The lanes are backend-forced
/// twins (sync dart fast-lane vs async FJS), so drift is silent —
/// these pins are the only defense. (Slope twins are pinned in
/// `batch_field_grid_test.dart`.)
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

List<(double, double, bool)> _key(SampledCurve c) => [
  for (final p in c.points) (p.x, p.y, p.valid),
];

List<(double, double)> _poiKey(SampledCurve c) => [
  for (final p in c.pois) (p.x, p.y),
];

void main() {
  group('batch twin agreement', () {
    test('function async agrees with sync', () async {
      final parser = MathParser();
      BatchEvaluationResult stub(String e, List<double> xs) =>
          BatchEvaluationSuccess(parser.evaluateMany(e, xs, const {}));
      final series = FunctionSeries.family(expressions: const ['x^2 - 2']);
      final sync = BatchSampling.sampleFunctionSync(
        ctx: _ctx(),
        series: series,
        parameters: PlotParameters.empty,
        evalBatch: stub,
      );
      final async = await BatchSampling.sampleFunctionAsync(
        ctx: _ctx(),
        series: series,
        parameters: PlotParameters.empty,
        evalBatch: (e, xs) async => stub(e, xs),
      );
      expect(_key(async.curve), orderedEquals(_key(sync.curve)));
      expect(_poiKey(async.curve), orderedEquals(_poiKey(sync.curve)));
      expect(async.diagnostic?.cause, sync.diagnostic?.cause);
    });

    test('parametric async agrees with sync', () async {
      final parser = MathParser();
      BatchEvaluationResult stub(String e, List<double> xs) =>
          BatchEvaluationSuccess(parser.evaluateMany(e, xs, const {}));
      final series = ParametricSeries(
        xExpression: 'cos(t)',
        yExpression: 'sin(t)',
      );
      final sync = BatchSampling.sampleParametricSync(
        ctx: _ctx(),
        series: series,
        evalBatch: stub,
      );
      final async = await BatchSampling.sampleParametricAsync(
        ctx: _ctx(),
        series: series,
        evalBatch: (e, xs) async => stub(e, xs),
      );
      expect(_key(async.curve), orderedEquals(_key(sync.curve)));
    });

    test('polar async agrees with sync', () async {
      final parser = MathParser();
      BatchEvaluationResult stub(String e, List<double> xs) =>
          BatchEvaluationSuccess(parser.evaluateMany(e, xs, const {}));
      final series = PolarSeries(rExpression: '5 + cos(theta)');
      final sync = BatchSampling.samplePolarSync(
        ctx: _ctx(),
        series: series,
        evalBatch: stub,
      );
      final async = await BatchSampling.samplePolarAsync(
        ctx: _ctx(),
        series: series,
        evalBatch: (e, xs) async => stub(e, xs),
      );
      expect(_key(async.curve), orderedEquals(_key(sync.curve)));
    });

    test('heatmap async agrees with sync', () async {
      BatchEvaluationResult stub(
        String e,
        List<double> xs,
        Map<String, double> params,
      ) {
        final y = params['y'] ?? 0.0;
        return BatchEvaluationSuccess([for (final x in xs) x + 2 * y]);
      }

      final series = HeatmapSeries(expression: 'x + 2*y', resolution: 10);
      final sync = BatchSampling.sampleHeatmapSync(
        ctx: _ctx(),
        series: series,
        parameters: PlotParameters.empty,
        evalGrid: stub,
      );
      final async = await BatchSampling.sampleHeatmapAsync(
        ctx: _ctx(),
        series: series,
        parameters: PlotParameters.empty,
        evalGrid: (e, xs, p) async => stub(e, xs, p),
      );
      expect(async.series.grid.values, orderedEquals(sync.series.grid.values));
    });

    test('vector async agrees with sync', () async {
      BatchEvaluationResult stub(
        String e,
        List<double> xs,
        Map<String, double> params,
      ) {
        final y = params['y'] ?? 0.0;
        return BatchEvaluationSuccess([for (final x in xs) e == 'y' ? y : -x]);
      }

      final series = VectorFieldSeries(dxExpression: 'y', dyExpression: '-x');
      final sync = BatchSampling.sampleVectorFieldSync(
        ctx: _ctx(),
        series: series,
        parameters: PlotParameters.empty,
        evalGrid: stub,
      );
      final async = await BatchSampling.sampleVectorFieldAsync(
        ctx: _ctx(),
        series: series,
        parameters: PlotParameters.empty,
        evalGrid: (e, xs, p) async => stub(e, xs, p),
      );
      expect(async.series.samples, orderedEquals(sync.series.samples));
    });

    test('batch result types support Equatable value equality', () {
      const s1 = BatchEvaluationSuccess([1.0, 2.0]);
      const s2 = BatchEvaluationSuccess([1.0, 2.0]);
      const s3 = BatchEvaluationSuccess([1.0, 3.0]);
      expect(s1, s2);
      expect(s1.hashCode, s2.hashCode);
      expect(s1, isNot(s3));

      const diag = PlotFrameDiagnostic(
        cause: PlotFrameFailureCause.missingRenderer,
        message: 'boom',
      );
      expect(
        const BatchEvaluationPartial([1.0], diag),
        const BatchEvaluationPartial([1.0], diag),
      );
      expect(
        const BatchEvaluationFailure(diag, [1.0]),
        const BatchEvaluationFailure(diag, [1.0]),
      );

      final curveA = BatchCurveResult(
        const SampledCurve([SampledPoint(x: 0, y: 1, valid: true)], [0]),
        diagnostic: diag,
      );
      final curveB = BatchCurveResult(
        const SampledCurve([SampledPoint(x: 0, y: 1, valid: true)], [0]),
        diagnostic: diag,
      );
      expect(curveA, curveB);
      expect(curveA.hashCode, curveB.hashCode);

      final gridA = BatchGridResult(
        SampledHeatmapSeries(
          HeatmapSeries(expression: 'x', resolution: 2),
          const SampledGrid(
            [],
            columns: 0,
            rows: 0,
            x: AxisSpan(0, 1),
            y: AxisSpan(0, 1),
          ),
          minZ: 0,
          maxZ: 1,
        ),
        diagnostic: diag,
      );
      final gridB = BatchGridResult(
        SampledHeatmapSeries(
          HeatmapSeries(expression: 'x', resolution: 2),
          const SampledGrid(
            [],
            columns: 0,
            rows: 0,
            x: AxisSpan(0, 1),
            y: AxisSpan(0, 1),
          ),
          minZ: 0,
          maxZ: 1,
        ),
        diagnostic: diag,
      );
      expect(gridA, gridB);
    });

    test('parametric and polar batch entry points accept parameters', () {
      final parser = MathParser();
      final p = PlotParameters.from(const {'k': 2.0});
      final param = BatchSampling.sampleParametricSync(
        ctx: _ctx(),
        series: ParametricSeries(xExpression: 't', yExpression: 't'),
        parameters: p,
        evalBatch: (e, xs) =>
            BatchEvaluationSuccess(parser.evaluateMany(e, xs, p.values)),
      );
      final polar = BatchSampling.samplePolarSync(
        ctx: _ctx(),
        series: PolarSeries(rExpression: 'k'),
        parameters: p,
        evalBatch: (e, xs) =>
            BatchEvaluationSuccess(parser.evaluateMany(e, xs, p.values)),
      );
      expect(param.curve.points, isNotEmpty);
      expect(polar.curve.points, isNotEmpty);
    });
  });
}
