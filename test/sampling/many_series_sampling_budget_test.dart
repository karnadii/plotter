// Regression for the many-series interactive sampling budget.

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  ParametricSeries curve(int i) => ParametricSeries(
    xExpression: '${0.35 + i * 0.02}*cos(t + phase)',
    yExpression: '${0.35 + i * 0.02}*sin(t + spin)',
    tMin: '0',
    tMax: '4 * pi',
  );

  Future<int> pointsFor(int count, PlotSamplingPhase phase) async {
    final sampler = SyncExpressionSampler(parser: MathParser());
    final frame = await sampler.sample(
      PlotSampleRequest(
        spec: PlotSpec(series: [for (var i = 0; i < count; i++) curve(i)]),
        config: ResolvedConfig(theme: PlotTheme.light()),
        panZoom: const PanZoom(),
        size: const ui.Size(640, 480),
        revision: 1,
        parameters: const PlotParameters({'phase': 0.3, 'spin': 0.7}),
        phase: phase,
      ),
    );
    expect(frame.series, hasLength(count));
    final first = frame.series.first;
    expect(first, isA<SampledCurveSeries>());
    return (first as SampledCurveSeries).curve.points.length;
  }

  test('many animated curves get a coarser interactive grid', () async {
    final single = await pointsFor(1, PlotSamplingPhase.interactive);
    final many = await pointsFor(24, PlotSamplingPhase.interactive);
    expect(many, lessThan(single), reason: '$many should be < $single');
    expect(many, greaterThan(100), reason: 'budget must not collapse detail');
  });

  test('a single high-frequency sweep is refined while animating', () async {
    final sampler = SyncExpressionSampler(parser: MathParser());
    final frame = await sampler.sample(
      PlotSampleRequest(
        spec: PlotSpec(
          series: [
            PolarSeries(
              rExpression: '1 + 0.3*cos(11*theta)',
              thetaMin: '0',
              thetaMax: '20 * pi',
            ),
          ],
        ),
        config: ResolvedConfig(theme: PlotTheme.light()),
        panZoom: const PanZoom(),
        size: const ui.Size(640, 480),
        revision: 1,
        phase: PlotSamplingPhase.interactive,
      ),
    );
    final points = (frame.series.single as SampledCurveSeries).curve.points;
    // The coarse base grid alone is ~897 points over 20*pi; adaptive
    // refinement must add midpoints on the high-frequency lobes so the
    // in-motion curve is not a polygon.
    expect(points.length, greaterThan(897), reason: '${points.length}');
  });

  test('region fill uses a coarser grid while animating', () async {
    Future<int> columnsFor(PlotSamplingPhase phase) async {
      final sampler = SyncExpressionSampler(parser: MathParser());
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(
            series: [
              RegionBetweenSeries(
                upperExpression: 'sin(x + phase)',
                lowerExpression: '0.3*x',
                xMin: '-4',
                xMax: '4',
              ),
            ],
          ),
          config: ResolvedConfig(theme: PlotTheme.light()),
          panZoom: const PanZoom(),
          size: const ui.Size(640, 480),
          revision: 1,
          parameters: const PlotParameters({'phase': 0.4}),
          phase: phase,
        ),
      );
      return (frame.series.single as SampledRegionBetweenSeries).samples.length;
    }

    final interactive = await columnsFor(PlotSamplingPhase.interactive);
    final settled = await columnsFor(PlotSamplingPhase.settled);
    expect(interactive, lessThan(settled), reason: '$interactive vs $settled');
    expect(interactive, greaterThan(50), reason: 'fill must stay well-sampled');
  });

  test('settled frames keep full resolution', () async {
    final interactive = await pointsFor(24, PlotSamplingPhase.interactive);
    final settled = await pointsFor(24, PlotSamplingPhase.settled);
    expect(settled, greaterThan(interactive));
  });
}
