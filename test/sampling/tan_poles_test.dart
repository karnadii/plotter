import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

void main() {
  group('Curve sampler asymptote handling', () {
    test('tan(x) breaks cleanly at the asymptote', () {
      final parser = MathParser();
      final viewport = const vp.ViewportSpec(
        xMin: 1.45,
        xMax: 1.7,
        yMin: -10,
        yMax: 10,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const size = Size(800, 600);
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final sampler = CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: 'tan(x)'),
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );

      // Two branches, one on each side of the pole. Both leave the window
      // right beside it, so nothing moves there while panning or zooming.
      expect(sampler.segmentStarts.length, 2);
      final last = sampler.points[sampler.segmentStarts[1] - 1];
      final next = sampler.points[sampler.segmentStarts[1]];
      final window = config.viewport.yMax;
      expect(last.y, greaterThan(window));
      expect(next.y, lessThan(-window));
      expect(last.x, lessThan(next.x));
      expect(next.x - last.x, lessThan(0.1));
    });
  });
}
