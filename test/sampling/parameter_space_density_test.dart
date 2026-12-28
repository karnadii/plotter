// Multi-cycle parameter ranges (polar rose at 12π) must keep enough
// samples per radian to look as smooth as a single-cycle curve.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/constants.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

void main() {
  group('calculateSteps parameter-space scaling', () {
    const width = 600.0;
    final base = CurveSampling.calculateSteps(2 * math.pi, width);

    test('single-cycle parameter range uses the base count', () {
      expect(
        CurveSampling.calculateSteps(2 * math.pi, width, parameterSpace: true),
        base,
      );
    });

    test('multi-cycle range scales density but respects the cap', () {
      final twelvePi = CurveSampling.calculateSteps(
        12 * math.pi,
        width,
        parameterSpace: true,
      );
      expect(twelvePi, greaterThan(base), reason: 'more samples for 6 cycles');
      expect(
        twelvePi,
        PlotConstants.maxParameterSpaceSamplingPoints,
        reason: 'multi-cycle range hits the 2x cap exactly',
      );
      final density = twelvePi / (12 * math.pi);
      expect(
        density,
        greaterThan(60),
        reason: 'at least 2x the old ~32 points/radian',
      );
    });

    test('large parameter ranges are not thinned by the >100 branch', () {
      final large = CurveSampling.calculateSteps(
        64 * math.pi,
        width,
        parameterSpace: true,
      );
      expect(large, PlotConstants.maxParameterSpaceSamplingPoints);
    });

    test('parametric multi-cycle range scales the same way', () {
      final para = CurveSampling.calculateSteps(
        12 * math.pi,
        width,
        parameterSpace: true,
      );
      expect(para, PlotConstants.maxParameterSpaceSamplingPoints);
    });

    test('function-space ranges are unaffected', () {
      expect(CurveSampling.calculateSteps(12 * math.pi, width), base);
    });
  });

  group('polar sampling density', () {
    test('a 12pi rose has materially more points than before', () async {
      const size = Size(600, 600);
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -1.2,
          xMax: 1.2,
          yMin: -1.2,
          yMax: 1.2,
          lockAspectRatio: true,
        ),
      );
      final spec = PlotSpec(
        series: [
          PolarSeries(
            rExpression: 'sin((a/b)*theta)',
            thetaMin: '0',
            thetaMax: '12 * pi',
          ),
        ],
      );
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: spec,
          config: config,
          panZoom: const PanZoom(),
          size: size,
          revision: 0,
          parameters: PlotParameters({'a': 5.0, 'b': 6.0}),
        ),
      );
      final curve = (frame.series.first as SampledCurveSeries).curve;
      expect(
        curve.points.length,
        PlotConstants.maxParameterSpaceSamplingPoints + 1,
      );
    });
  });
}
