import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;

/// Settled parametric/polar frames run one batched
/// chord-deviation refinement round-trip (the interactive lanes
/// already refine; settled lanes never did, aliasing tight curves).
/// Pinned by counting evaluator calls and by point growth on
/// high-curvature signals: exactly one extra batch round-trip, and
/// strictly more points.
///
/// Oracle hygiene matters here: chord deviation measures corners, not
/// amplitude. Smooth sines and index spikes both defeat it (their
/// midpoints land near the chord and correctly refine nothing), so the
/// signals below are cusps (parametric) and a narrow bump (polar) —
/// true functions of the swept variable, so midpoints evaluate
/// consistently.
PlotRenderContext _ctx() {
  const viewport = vp.ViewportSpec(
    xMin: 0,
    xMax: 1,
    yMin: -10,
    yMax: 110,
    lockAspectRatio: false,
  );
  final config = ResolvedConfig().copyWith(viewport: viewport);
  return PlotRenderContext(config, const PanZoom(), const Size(400, 400));
}

/// Cusped wave `|sin(400π(t − 0.000625))|`: minima every 0.0025 world
/// units starting half a base-grid bin off the grid (base step at
/// 400px is 1/800 = 0.00125), so every cusp falls strictly between
/// samples and the chord cuts across it (~2.6px deviation on the
/// parametric viewport, ~150px on polar radii, both well above the
/// 0.75px gate). A true function of the swept variable, so midpoints
/// evaluate consistently. (Smooth sines, spikes, and narrow Gaussians
/// all defeat the metric: their midpoints land near the chord and
/// correctly refine nothing — chord deviation measures corners, not
/// amplitude.)
List<double> _cusps(List<double> values) => values
    .map((t) => math.sin(400.0 * math.pi * (t - 0.000625)).abs())
    .toList();

void main() {
  group('settled refinement', () {
    test('settled parametric async refines once', () async {
      var calls = 0;
      Future<BatchEvaluationResult> eval(String expr, List<double> xs) async {
        calls++;
        final bound = double.tryParse(expr);
        if (bound != null) return BatchEvaluationSuccess([bound]);
        if (expr == 't') return BatchEvaluationSuccess(xs);
        return BatchEvaluationSuccess(_cusps(xs));
      }

      final sample = await BatchSampling.sampleParametricAsync(
        ctx: _ctx(),
        series: ParametricSeries.family(
          xExpressions: const ['t'],
          yExpressions: const ['cusps'],
          tMin: '0',
          tMax: '1',
        ),
        evalBatch: eval,
      );
      // 2 bounds + x + y + exactly one x/y midpoint pair.
      expect(calls, 6);
      // Base linspace over t in [0, 1] at 400px is 801 points; the
      // cusps force insertions.
      expect(sample.curve.points.length, greaterThan(801));
    });

    test('settled parametric sync refines once', () {
      var calls = 0;
      BatchEvaluationResult eval(String expr, List<double> xs) {
        calls++;
        final bound = double.tryParse(expr);
        if (bound != null) return BatchEvaluationSuccess([bound]);
        if (expr == 't') return BatchEvaluationSuccess(xs);
        return BatchEvaluationSuccess(_cusps(xs));
      }

      final sample = BatchSampling.sampleParametricSync(
        ctx: _ctx(),
        series: ParametricSeries.family(
          xExpressions: const ['t'],
          yExpressions: const ['cusps'],
          tMin: '0',
          tMax: '1',
        ),
        evalBatch: eval,
      );
      expect(calls, 6);
      expect(sample.curve.points.length, greaterThan(801));
    });

    test('settled polar async refines once', () async {
      var calls = 0;
      Future<BatchEvaluationResult> eval(String expr, List<double> xs) async {
        calls++;
        return BatchEvaluationSuccess(_cusps(xs));
      }

      final sample = await BatchSampling.samplePolarAsync(
        ctx: _ctx(),
        series: PolarSeries(rExpression: 'r', thetaMin: '0', thetaMax: '1'),
        evalBatch: eval,
      );
      // r batch + exactly one r midpoint batch (no bounds evals, no
      // predicate on this lane).
      expect(calls, 2);
      expect(sample.curve.points.length, greaterThan(801));
    });

    test('settled polar sync refines once', () {
      var calls = 0;
      BatchEvaluationResult eval(String expr, List<double> xs) {
        calls++;
        return BatchEvaluationSuccess(_cusps(xs));
      }

      final sample = BatchSampling.samplePolarSync(
        ctx: _ctx(),
        series: PolarSeries(rExpression: 'r', thetaMin: '0', thetaMax: '1'),
        evalBatch: eval,
      );
      expect(calls, 2);
      expect(sample.curve.points.length, greaterThan(801));
    });
  });
}
