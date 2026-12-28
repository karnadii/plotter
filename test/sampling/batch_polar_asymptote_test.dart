import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;

/// Batch polar applies the same canvas-jump asymptote
/// segmentation as the sync lane (`_doSamplePolar`). Adjacent finite
/// samples across a pole must split segments, not streak.
PlotRenderContext _ctx() {
  const viewport = vp.ViewportSpec(
    xMin: -10,
    xMax: 10,
    yMin: -10,
    yMax: 10,
    lockAspectRatio: false,
  );
  final config = ResolvedConfig().copyWith(viewport: viewport);
  return PlotRenderContext(config, const PanZoom(), const Size(400, 400));
}

void main() {
  test('batch polar splits finite samples across a pole', () {
    final ctx = _ctx();
    final series = PolarSeries(rExpression: 'x', thetaMin: '0', thetaMax: '1');
    // Pole at a half-step offset (800 steps over 0..1) so no sample
    // lands exactly on it: neighbors are ±1600, both finite. Without
    // canvas-jump segmentation the lane emits one streak segment.
    const pole = 0.500625;
    final sample = BatchSampling.samplePolarSync(
      ctx: ctx,
      series: series,
      evalBatch: (expr, xs) {
        if (expr == 'x') {
          return BatchEvaluationSuccess(
            xs.map((t) => 1.0 / (t - pole)).toList(),
          );
        }
        return BatchEvaluationSuccess(xs);
      },
    );
    expect(sample.curve.points.isNotEmpty, isTrue);
    expect(
      sample.curve.segmentStarts.length,
      greaterThan(1),
      reason: 'pole at theta=$pole must split batch polar segments',
    );
  });
}
