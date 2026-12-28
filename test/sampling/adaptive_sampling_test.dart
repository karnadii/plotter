import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/core/constants.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

void main() {
  group('Adaptive LoD Sampling Tests', () {
    test('Flat line does not trigger extra subdivisions', () {
      final parser = MathParser();
      final viewport = const vp.ViewportSpec(
        xMin: -10,
        xMax: 10,
        yMin: -10,
        yMax: 10,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const size = Size(800, 600);
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final overdrawMultiplier = 1.0 + 2 * PlotConstants.overdrawRatio;
      final evalRange = 20.0 * overdrawMultiplier;
      final evalWidth = size.width * overdrawMultiplier;
      final baseSteps = CurveSampling.calculateSteps(evalRange, evalWidth);
      final sampler = CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: '2'),
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );

      // A flat line should have exactly baseSteps + 1 points since no subdivisions happen
      expect(sampler.points.length, baseSteps + 1);
    });

    test('Highly oscillating function triggers subdivisions', () {
      final parser = MathParser();
      final viewport = const vp.ViewportSpec(
        xMin: 0.01,
        xMax: 0.1,
        yMin: -2.0,
        yMax: 2.0,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const size = Size(800, 600);
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final baseSteps = CurveSampling.calculateSteps(0.09, size.width);
      final sampler = CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: 'sin(1/x)'),
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );

      // sin(1/x) oscillates heavily on [0.01, 0.1], so it should trigger subdivision
      expect(sampler.points.length, greaterThan(baseSteps + 1));
    });
  });
}
