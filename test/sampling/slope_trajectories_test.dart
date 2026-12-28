import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Slope-field trajectory stitching guards.
Future<PlotFrame> _sample(List<Offset> ics) {
  final sampler = SyncExpressionSampler();
  final series = SlopeFieldSeries(
    expression: 'y',
    resolution: 6,
    initialConditions: ics,
  );
  const viewport = ViewportSpec(xMin: -5, xMax: 5, yMin: -5, yMax: 5);
  return sampler.sample(
    PlotSampleRequest(
      spec: PlotSpec(series: [series]),
      config: ResolvedConfig(viewport: viewport),
      panZoom: const PanZoom(),
      size: const Size(400, 300),
      revision: 0,
    ),
  );
}

void main() {
  group('SlopeField trajectory stitching', () {
    test(
      'forward/backward passes join without a duplicated start point',
      () async {
        final frame = await _sample(const [Offset(0, 1)]);
        final sampled = frame.series.first as SampledSlopeFieldSeries;
        expect(sampled.trajectories, hasLength(1));
        final points = sampled.trajectories.first.points;
        expect(points.length, greaterThan(2));
        // Both passes move monotonically in x; the join must preserve
        // strict increase. The old skip(1) kept two copies of the start
        // (equal consecutive pair) and dropped the far endpoint.
        for (var i = 0; i + 1 < points.length; i++) {
          expect(
            points[i + 1].x,
            greaterThan(points[i].x),
            reason: 'points $i and ${i + 1} break strict x increase',
          );
        }
      },
    );

    test('non-finite initial condition yields no NaN trajectory', () async {
      final frame = await _sample(const [Offset(double.nan, 1)]);
      final sampled = frame.series.first as SampledSlopeFieldSeries;
      for (final traj in sampled.trajectories) {
        for (final p in traj.points) {
          expect(
            p.valid && (!p.x.isFinite || !p.y.isFinite),
            isFalse,
            reason: 'must not emit valid non-finite points',
          );
        }
      }
      // The degenerate condition is skipped, so no trajectory survives.
      expect(sampled.trajectories, isEmpty);
    });
  });
}
