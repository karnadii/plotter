// Regression: an animated θ/t sweep must resample on every parameter
// change. Parameter-space series (polar/parametric) store the animated
// range in the cache key's xMin/xRange; those must be keyed exactly, not
// quantized to the viewport-geometry 0.5-unit grid, or the curve only
// updates at 0.5-radian boundaries (visible stepping while the slider
// moves smoothly).

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  test('polar sweep resamples for sub-0.5 theta changes', () async {
    const size = Size(400, 400);
    final config = ResolvedConfig(
      viewport: const ViewportSpec(
        xMin: -1.2,
        xMax: 1.2,
        yMin: -1.2,
        yMax: 1.2,
        lockAspectRatio: true,
      ),
    );
    final sampler = SyncExpressionSampler(parser: MathParser());
    final params = PlotParameters({'a': 5.0, 'b': 6.0});

    Future<SampledCurve> curveAt(double theta) async {
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(
            series: [
              PolarSeries(
                rExpression: 'sin((a/b)*theta)',
                thetaMin: '0',
                thetaMax: '$theta',
              ),
            ],
          ),
          config: config,
          panZoom: const PanZoom(),
          size: size,
          revision: 7,
          parameters: params,
        ),
      );
      return (frame.series.first as SampledCurveSeries).curve;
    }

    // 5.10 and 5.20 fall in the same 0.5-unit bucket. The endpoint of the
    // sampled curve is at thetaMax, so distinct thetas must give distinct
    // endpoint geometry — a stale cache hit would reuse the 5.10 curve.
    final a = await curveAt(5.10);
    final b = await curveAt(5.20);
    final endA = a.points.last;
    final endB = b.points.last;
    expect(
      endA.x == endB.x && endA.y == endB.y,
      isFalse,
      reason: 'theta 5.10 and 5.20 must produce distinct endpoint geometry',
    );
  });
}
