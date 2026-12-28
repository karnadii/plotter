import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;

/// Batch lanes for field/grid series. Heatmap costs one
/// batch per row, vector two, slope one per direction-grid row plus
/// sequential scalar evaluations for trajectories. Geometry matches
/// the sync lane exactly (which delegates to the same builders).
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

/// Evaluates `x + 2*y`, `y`, `-x`, `1`-style linear forms from the
/// row parameters — a true function of (xs, params) so positions and
/// values stay consistent.
BatchEvaluationResult _linear(
  String expression,
  List<double> xs,
  Map<String, double> params,
) {
  final y = params['y'] ?? 0.0;
  double f(double x) {
    switch (expression) {
      case 'x + 2*y':
        return x + 2 * y;
      case 'y':
        return y;
      case '-x':
        return -x;
      case '1':
        return 1.0;
      case 'x + y':
        return x + y;
      default:
        return double.nan;
    }
  }

  return BatchEvaluationSuccess([for (final x in xs) f(x)]);
}

void main() {
  group('batch field lanes', () {
    test('heatmap costs one batch per row with row-major values', () async {
      final calls = <int>[];
      final sample = await BatchSampling.sampleHeatmapAsync(
        ctx: _ctx(),
        series: HeatmapSeries(expression: 'x + 2*y', resolution: 10),
        parameters: PlotParameters.empty,
        evalGrid: (expr, xs, params) async {
          calls.add(xs.length);
          return _linear(expr, xs, params);
        },
      );
      // Resolution 10 → 10 rows of 10 cells.
      expect(calls, hasLength(10));
      expect(calls.every((n) => n == 10), isTrue);
      final heat = sample.series;
      expect(heat.grid.values, hasLength(100));
      // Row-major: z[j][i] = x_i + 2*y_j.
      final dx = 10.0 / 10;
      for (var j = 0; j < 10; j++) {
        final y = -5 + (j + 0.5) * dx;
        for (var i = 0; i < 10; i++) {
          final x = -5 + (i + 0.5) * dx;
          expect(heat.grid.values[j * 10 + i], closeTo(x + 2 * y, 1e-12));
        }
      }
      expect(sample.diagnostic, isNull);
    });

    test('heatmap captures the first row diagnostic', () async {
      final sample = await BatchSampling.sampleHeatmapAsync(
        ctx: _ctx(),
        series: HeatmapSeries(expression: 'x + 2*y', resolution: 4),
        parameters: PlotParameters.empty,
        evalGrid: (expr, xs, params) async {
          if ((params['y'] ?? 0) < -2) {
            return BatchEvaluationPartial(
              [for (final x in xs) x],
              const PlotFrameDiagnostic(
                cause: PlotFrameFailureCause.engineFault,
                message: 'row fault',
              ),
            );
          }
          return _linear(expr, xs, params);
        },
      );
      expect(sample.diagnostic?.message, 'row fault');
    });

    test('vector pairs dx/dy per row with magnitudes', () {
      final calls = <String>[];
      final sample = BatchSampling.sampleVectorFieldSync(
        ctx: _ctx(),
        series: VectorFieldSeries(dxExpression: 'y', dyExpression: '-x'),
        parameters: PlotParameters.empty,
        evalGrid: (expr, xs, params) {
          calls.add(expr);
          return _linear(expr, xs, params);
        },
      );
      // Two batches (dx, dy) per row, alternating.
      expect(calls.length, greaterThan(2));
      expect(calls.length.isEven, isTrue);
      for (var k = 0; k < calls.length; k += 2) {
        expect(calls[k], 'y');
        expect(calls[k + 1], '-x');
      }
      final field = sample.series;
      expect(field.samples, isNotEmpty);
      for (final s in field.samples) {
        expect(s.dx, closeTo(s.y, 1e-12));
        expect(s.dy, closeTo(-s.x, 1e-12));
      }
      // No magnitude colors requested → computed bounds stay null.
      expect(field.computedMinMagnitude, isNull);
      expect(field.computedMaxMagnitude, isNull);
    });

    test('vector computes magnitude bounds on request', () {
      final sample = BatchSampling.sampleVectorFieldSync(
        ctx: _ctx(),
        series: VectorFieldSeries(
          dxExpression: 'y',
          dyExpression: '-x',
          magnitudeColors: const [Color(0xFF000000), Color(0xFFFFFFFF)],
        ),
        parameters: PlotParameters.empty,
        evalGrid: _linear,
      );
      final field = sample.series;
      expect(field.computedMinMagnitude, isNotNull);
      expect(field.computedMaxMagnitude, isNotNull);
      expect(
        field.computedMinMagnitude!,
        lessThanOrEqualTo(field.computedMaxMagnitude!),
      );
    });

    test('slope matches the sync lane tick-for-tick', () async {
      final series = SlopeFieldSeries(
        expression: '1',
        resolution: 6,
        initialConditions: const [Offset(-1, 1)],
      );
      final ctx = _ctx();
      final parser = MathParser();
      final syncFrame = await SyncExpressionSampler(parser: parser).sample(
        PlotSampleRequest(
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
        ),
      );
      final expected = (syncFrame.series.first as SampledSlopeFieldSeries);
      final sample = await BatchSampling.sampleSlopeFieldAsync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalGrid: (expr, xs, params) async =>
            BatchEvaluationSuccess([for (final _ in xs) 1.0]),
      );
      final actual = sample.series;
      expect(actual.field, hasLength(expected.field.length));
      for (var i = 0; i < actual.field.length; i++) {
        expect(actual.field[i], equals(expected.field[i]));
      }
      expect(actual.trajectories, hasLength(1));
      final traj = actual.trajectories.first.points;
      expect(traj, isNotEmpty);
      // Constant slope 1 from (-1, 1) reaches the right edge.
      expect(traj.last.x, closeTo(5.0, 1e-9));
      expect(
        traj.map((p) => p.y).toList(),
        orderedEquals(expected.trajectories.first.points.map((p) => p.y)),
      );
      expect(
        traj.map((p) => p.x).toList(),
        orderedEquals(expected.trajectories.first.points.map((p) => p.x)),
      );
    });

    test(
      'slope async trajectory budget truncates instead of hanging',
      () async {
        final series = SlopeFieldSeries(
          expression: '1',
          resolution: 6,
          initialConditions: const [Offset(-1, 1)],
        );
        var scalarEvals = 0;
        Future<BatchEvaluationResult> counting(
          String expr,
          List<double> xs,
          Map<String, double> params,
        ) async {
          if (xs.length == 1) scalarEvals++;
          return BatchEvaluationSuccess([for (final _ in xs) 1.0]);
        }

        final capped = await BatchSampling.sampleSlopeFieldAsync(
          ctx: _ctx(),
          series: series,
          parameters: PlotParameters.empty,
          evalGrid: counting,
          maxTrajectoryEvals: 10,
        );
        // 10 scalar evals ≈ one dp45 step: the trajectory stops almost
        // immediately but keeps its seed point (partial, not empty).
        // Only scalar (single-x) calls count toward the budget — grid
        // rows are multi-x batches and never touch it.
        expect(scalarEvals, lessThanOrEqualTo(10 + 7));
        expect(capped.series.trajectories, hasLength(1));
        expect(capped.series.trajectories.first.points, isNotEmpty);
        expect(
          capped.diagnostic?.cause,
          PlotFrameFailureCause.trajectoryBudgetExhausted,
        );

        final uncapped = await BatchSampling.sampleSlopeFieldAsync(
          ctx: _ctx(),
          series: series,
          parameters: PlotParameters.empty,
          evalGrid: counting,
        );
        expect(uncapped.diagnostic, isNull);
        expect(
          uncapped.series.trajectories.first.points.length,
          greaterThan(capped.series.trajectories.first.points.length),
        );
      },
    );

    test('slope sync and async lanes agree', () async {
      final series = SlopeFieldSeries(
        expression: 'x + y',
        resolution: 6,
        initialConditions: const [Offset(0, 0)],
      );
      BatchEvaluationResult stub(
        String expr,
        List<double> xs,
        Map<String, double> params,
      ) => _linear(expr, xs, params);
      final sync = BatchSampling.sampleSlopeFieldSync(
        ctx: _ctx(),
        series: series,
        parameters: PlotParameters.empty,
        evalGrid: stub,
      );
      final async = await BatchSampling.sampleSlopeFieldAsync(
        ctx: _ctx(),
        series: series,
        parameters: PlotParameters.empty,
        evalGrid: (e, x, p) async => stub(e, x, p),
      );
      List<(double, double, bool)> key(SampledCurve c) => [
        for (final p in c.points) (p.x, p.y, p.valid),
      ];

      expect(async.series.field, equals(sync.series.field));
      expect(async.series.trajectories.length, sync.series.trajectories.length);
      for (var t = 0; t < async.series.trajectories.length; t++) {
        expect(
          key(async.series.trajectories[t]),
          orderedEquals(key(sync.series.trajectories[t])),
        );
      }
    });

    test('heatmap matches the sync sampler cell-for-cell', () async {
      final series = HeatmapSeries(expression: 'x + 2*y', resolution: 10);
      final ctx = _ctx();
      final parser = MathParser();
      final frame = await SyncExpressionSampler(parser: parser).sample(
        PlotSampleRequest(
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
        ),
      );
      final expected = frame.series.first as SampledHeatmapSeries;
      final sample = await BatchSampling.sampleHeatmapAsync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalGrid: (expr, xs, params) async => _linear(expr, xs, params),
      );
      // Delegation pin: sync lane output equals the batch lane on the
      // same math (x + 2*y over identical cells).
      expect(sample.series.grid.values, orderedEquals(expected.grid.values));
    });
  });
}
