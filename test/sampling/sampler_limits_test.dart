import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Sampling-correctness guards.
///
/// Each test pins the fixed behavior; together they fail on the
/// pre-fix implementation (stale grids, dropped diagnostics, phantom
/// crossings, cache misses on subpixel pans).
PlotRenderContext _ctx({
  double xMin = -5,
  double xMax = 5,
  double yMin = -5,
  double yMax = 5,
  Size size = const Size(400, 400),
  ScaleSpec scale = const ScaleSpec(),
}) {
  final config = ResolvedConfig().copyWith(
    viewport: vp.ViewportSpec(
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
      lockAspectRatio: false,
    ),
    scale: scale,
  );
  return PlotRenderContext(config, const PanZoom(), size);
}

Future<PlotFrame> _sampleSync(PlotSpec spec) {
  final sampler = SyncExpressionSampler();
  return sampler.sample(
    PlotSampleRequest(
      spec: spec,
      config: ResolvedConfig().copyWith(
        viewport: const vp.ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: false,
        ),
      ),
      panZoom: const PanZoom(),
      size: const Size(400, 400),
      revision: 1,
    ),
  );
}

void main() {
  group('sampling guards', () {
    test('degenerate function sync frame carries rangeDegenerate', () async {
      final frame = await _sampleSync(
        PlotSpec(
          series: [FunctionSeries(expression: 'x', xMin: '5', xMax: '-5')],
        ),
      );
      expect(frame.diagnostic, isNotNull);
      expect(frame.diagnostic!.cause, PlotFrameFailureCause.rangeDegenerate);
      expect(frame.status, PlotSampleStatus.error);
    });

    test('degenerate parametric sync frame carries rangeDegenerate', () async {
      final frame = await _sampleSync(
        PlotSpec(
          series: [
            ParametricSeries(
              xExpression: 't',
              yExpression: 't',
              tMin: '1',
              tMax: '0',
            ),
          ],
        ),
      );
      expect(frame.diagnostic, isNotNull);
      expect(frame.diagnostic!.cause, PlotFrameFailureCause.rangeDegenerate);
      expect(frame.status, PlotSampleStatus.error);
    });

    test('degenerate polar sync frame carries rangeDegenerate', () async {
      final frame = await _sampleSync(
        PlotSpec(
          series: [
            PolarSeries.family(
              rExpressions: const ['1'],
              thetaMin: '0',
              thetaMax: '${double.infinity}',
            ),
          ],
        ),
      );
      expect(frame.diagnostic, isNotNull);
      expect(frame.diagnostic!.cause, PlotFrameFailureCause.rangeDegenerate);
      expect(frame.status, PlotSampleStatus.error);
    });

    test('healthy sync frame stays complete with null diagnostic', () async {
      final frame = await _sampleSync(
        PlotSpec(series: [FunctionSeries(expression: 'x')]),
      );
      expect(frame.diagnostic, isNull);
      expect(frame.status, PlotSampleStatus.complete);
      expect(frame.series, isNotEmpty);
    });

    test('all-NaN sync frame is a clean empty, not an error', () async {
      // No degenerate range here (clips are absent, the predicate just
      // excludes everything) — an empty result from evaluation alone
      // must not synthesize a diagnostic.
      final frame = await _sampleSync(
        PlotSpec(
          series: [FunctionSeries(expression: 'x', domainPredicate: '0')],
        ),
      );
      expect(frame.diagnostic, isNull);
      expect(frame.status, PlotSampleStatus.complete);
    });

    test('same implicit expr, different resolution, different grids', () {
      final parser = MathParser();
      final holder = CurveCacheHolder();
      final lo = CurveSampling.sampleImplicit(
        _ctx(),
        ImplicitSeries(expression: 'x^2 + y^2 = 9', resolution: 50),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final hi = CurveSampling.sampleImplicit(
        _ctx(),
        ImplicitSeries(expression: 'x^2 + y^2 = 9', resolution: 100),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      expect(lo.grid.columns, 50);
      expect(hi.grid.columns, 100);
      expect(hi.grid.values.length, greaterThan(lo.grid.values.length));
    });

    test('same contour expr, different resolution, different grids', () {
      final parser = MathParser();
      final holder = CurveCacheHolder();
      const expression = 'x^2 + y^2';
      final lo = CurveSampling.sampleContour(
        _ctx(),
        ContourSeries(
          expression: expression,
          levels: const [9.0],
          resolution: 50,
        ),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final hi = CurveSampling.sampleContour(
        _ctx(),
        ContourSeries(
          expression: expression,
          levels: const [9.0],
          resolution: 100,
        ),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      expect(lo.grid.columns, 50);
      expect(hi.grid.columns, 100);
      expect(hi.grid.values.length, greaterThan(lo.grid.values.length));
    });

    test('trajectory gap splits segments on invalid transition', () {
      // dy/dx = 0 from (-4, 0): horizontal trajectory crossing the
      // log-x boundary, so leading points are invalid (x <= 0).
      final sample = BatchSampling.sampleSlopeFieldSync(
        ctx: _ctx(scale: ScaleSpec.logX),
        series: SlopeFieldSeries(
          expression: '0',
          resolution: 8,
          initialConditions: const [Offset(-4, 0.5)],
          stepCount: 50,
        ),
        parameters: PlotParameters.empty,
        evalGrid: (expression, xs, params) =>
            BatchEvaluationSuccess(List<double>.filled(xs.length, 0.0)),
      );
      expect(sample.series.trajectories, isNotEmpty);
      final trajectory = sample.series.trajectories.first;
      final firstValid = trajectory.points.indexWhere((p) => p.valid);
      expect(firstValid, greaterThan(0));
      expect(trajectory.segmentStarts, equals([firstValid]));
    });

    test('intersection gap on one side is a domain boundary', () {
      SampledPoint pt(double x, double y) =>
          SampledPoint(x: x, y: y, valid: true);
      // a: y = x - 2 with a gap exactly at the zero (x = 2).
      final a = SampledCurve(
        [pt(0, -2), pt(1, -1), SampledPoint.invalid, pt(3, 1), pt(4, 2)],
        const [0, 3],
      );
      // b: y = 0, continuous through the gap.
      final b = SampledCurve(
        [pt(0, 0), pt(1, 0), pt(2, 0), pt(3, 0), pt(4, 0)],
        const [0],
      );
      final hits = CurveSampling.sampleIntersections(a, b, xMin: 0, xMax: 4);
      // The stale anchor (a@1, b@1) must not bridge the gap at x = 2.
      expect(hits, isEmpty);
    });

    test('intersection without a gap still reports the crossing', () {
      SampledPoint pt(double x, double y) =>
          SampledPoint(x: x, y: y, valid: true);
      final a = SampledCurve(
        [pt(0, -2), pt(1, -1), pt(2, 0), pt(3, 1), pt(4, 2)],
        const [0],
      );
      final b = SampledCurve(
        [pt(0, 0), pt(1, 0), pt(2, 0), pt(3, 0), pt(4, 0)],
        const [0],
      );
      final hits = CurveSampling.sampleIntersections(a, b, xMin: 0, xMax: 4);
      expect(hits, hasLength(1));
      expect(hits.first.x, closeTo(2.0, 1e-9));
    });

    test('polar sampleCount 0 degrades to the single-point grid', () {
      final parser = MathParser();
      final ctx = _ctx();
      BatchEvaluationResult eval(String e, List<double> xs) =>
          BatchEvaluationSuccess(parser.evaluateMany(e, xs, const {}));
      final zero = BatchSampling.samplePolarSync(
        ctx: ctx,
        series: PolarSeries.family(
          rExpressions: const ['1'],
          thetaMin: '0',
          thetaMax: '1',
        ),
        evalBatch: eval,
        sampleCount: 0,
      );
      final one = BatchSampling.samplePolarSync(
        ctx: ctx,
        series: PolarSeries.family(
          rExpressions: const ['1'],
          thetaMin: '0',
          thetaMax: '1',
        ),
        evalBatch: eval,
        sampleCount: 1,
      );
      expect(zero.curve.points.length, one.curve.points.length);
      expect(zero.diagnostic?.cause, one.diagnostic?.cause);
    });

    test('cache hit survives a subpixel pan', () {
      final parser = MathParser();
      final holder = CurveCacheHolder();
      final series = FunctionSeries(expression: 'sin(x)');
      const params = PlotParameters.empty;
      final first = CurveSampling.sampleFunction(
        _ctx(),
        series,
        parser,
        params,
        holder: holder,
      );
      // 0.001 math units on a 10-unit / 400px viewport is a 0.04px pan:
      // well inside one 0.5px quantization bin.
      final second = CurveSampling.sampleFunction(
        _ctx(xMin: -4.999, xMax: 5.001),
        series,
        parser,
        params,
        holder: holder,
      );
      expect(identical(first, second), isTrue);
    });

    test('a full-unit pan still invalidates the cache', () {
      final parser = MathParser();
      final holder = CurveCacheHolder();
      final series = FunctionSeries(expression: 'sin(x)');
      const params = PlotParameters.empty;
      final first = CurveSampling.sampleFunction(
        _ctx(),
        series,
        parser,
        params,
        holder: holder,
      );
      final second = CurveSampling.sampleFunction(
        _ctx(xMin: -4, xMax: 6),
        series,
        parser,
        params,
        holder: holder,
      );
      expect(identical(first, second), isFalse);
    });

    test('unrelated animated params keep sharing the curve cache', () {
      final parser = MathParser();
      final holder = CurveCacheHolder();
      final series = FunctionSeries(expression: 'x');
      final first = CurveSampling.sampleFunction(
        _ctx(),
        series,
        parser,
        const PlotParameters({'a': 1.0}),
        holder: holder,
      );
      final second = CurveSampling.sampleFunction(
        _ctx(),
        series,
        parser,
        const PlotParameters({'a': 2.0}),
        holder: holder,
      );
      expect(identical(first, second), isTrue);
      final third = CurveSampling.sampleFunction(
        _ctx(),
        FunctionSeries(expression: 'a*x'),
        parser,
        const PlotParameters({'a': 2.0}),
        holder: holder,
      );
      expect(identical(first, third), isFalse);
    });
  });
}
