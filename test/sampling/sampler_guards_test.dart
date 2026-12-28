import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Guards for the batched grid sampler and its sync/build lanes:
/// invalid-expression fast-reject, per-cell fail-soft, domain-predicate null
/// safety, non-finite parametric bounds, and slope-field sample reuse.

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

PlotSampleRequest _request(PlotSeries series) => PlotSampleRequest(
  spec: PlotSpec(series: [series]),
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
  revision: 0,
);

/// Host parser that honours the parameterized contract except for throwing
/// on positive x — the per-cell fail-soft case on implicit/contour grids.
class _ThrowingParamParser extends ExpressionParser {
  @override
  bool get isReady => true;

  @override
  ValueListenable<bool> get readySignal => ExpressionParser.alwaysReady;

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) => _value(x);

  @override
  ImplicitResolution resolveImplicit(String expression) =>
      ExpressionParser.defaultImplicitInference(expression);

  double _value(double x) {
    if (x > 0) throw StateError('host parser boom at x=$x');
    return 1.0;
  }
}

void main() {
  group('sampler guards', () {
    test('invalid expression is not re-parsed per row', () {
      final parser = MathParser();
      // Proven parse failure already pinned by plotter_parsing_sampling_test.dart: passes
      // _isValidInput, normalizes to `x(1,2)`, and throws in the grammar.
      const invalid = 'theta(1,2)';

      // Repeated bulk calls mimic one grid row each: the denylist must
      // short-circuit after the single failed compile.
      for (var row = 0; row < 6; row++) {
        final values = parser.evaluateMany(invalid, const [
          0.0,
          1.0,
        ], const <String, double>{});
        expect(values.every((v) => v.isNaN), isTrue);
      }
      expect(parser.parseCount, 1);

      // Same contract when the expression reaches a real grid. Without the
      // denylist check this would be one parse per grid row (~140 here).
      final gridParser = MathParser();
      final sampled = CurveSampling.sampleContour(
        _ctx(),
        ContourSeries(expression: invalid),
        gridParser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      expect(sampled.grid.values.every((v) => v.isNaN), isTrue);
      expect(gridParser.parseCount, 1);
    });

    test('throwing parameterized parser degrades per cell', () {
      final sampled = CurveSampling.sampleImplicit(
        _ctx(),
        ImplicitSeries(expression: 'x = 0'),
        _ThrowingParamParser(),
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      // Cells at x <= 0 survive; only the throwing cells become NaN.
      expect(sampled.grid.values.any((v) => v == 1.0), isTrue);
      expect(sampled.grid.values.any((v) => v.isNaN), isTrue);
    });

    test(
      'batch lanes tolerate evalPredicate with no series predicate',
      () async {
        final ctx = _ctx();
        final series = FunctionSeries(expression: 'x');
        List<double> eval(String expression, List<double> xs) =>
            List<double>.from(xs);
        List<double> predicate(String expression, List<double> xs) =>
            List<double>.filled(xs.length, 1.0);

        final sync = CurveSampling.sampleFunctionBatchSync(
          ctx: ctx,
          series: series,
          evalBatch: eval,
          evalPredicate: predicate,
        );
        expect(sync.points.any((p) => p.valid), isTrue);

        final async = await CurveSampling.sampleFunctionBatchAsync(
          ctx: ctx,
          series: series,
          evalBatch: (expression, xs) async => eval(expression, xs),
          evalPredicate: (expression, xs) async => predicate(expression, xs),
        );
        expect(async.points.any((p) => p.valid), isTrue);
      },
    );

    test('sync parametric rejects non-finite tMin/tMax', () {
      final parser = MathParser();
      final ctx = _ctx();
      for (final bounds in [('1 / 0', '2'), ('0', '1 / 0')]) {
        final series = ParametricSeries(
          xExpression: 't',
          yExpression: 't',
          tMin: bounds.$1,
          tMax: bounds.$2,
        );
        final curve = CurveSampling.sampleParametric(
          ctx,
          series,
          parser,
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );
        expect(curve.points, isEmpty);
        expect(
          CurveSampling.degenerateDiagnostic(
            ctx: ctx,
            series: series,
            parser: parser,
            parameters: PlotParameters.empty,
          )?.cause,
          PlotFrameFailureCause.rangeDegenerate,
        );
      }
    });

    test(
      'unchanged slope-field samples retain identity across frames',
      () async {
        final sampler = SyncExpressionSampler();
        final series = SlopeFieldSeries(
          expression: '1',
          resolution: 6,
          initialConditions: const [Offset(0, 0)],
        );
        final request = _request(series);
        final first = await sampler.sample(request);
        final second = await sampler.sample(request);

        expect(first.series, hasLength(1));
        final slope = first.series.first as SampledSlopeFieldSeries;
        expect(slope.trajectories, isNotEmpty);
        expect(second.series.first, isA<SampledSlopeFieldSeries>());
        // Without the structural comparison this is a fresh wrapper with
        // identity-only SampledCurve geometry on every frame.
        expect(identical(first.series.first, second.series.first), isTrue);
      },
    );
  });
}
