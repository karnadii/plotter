import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Cache-key quantization must stay inside the sampler's overdraw
/// margin. A fixed 0.5-world-unit bin let two narrow viewports 0.4 apart
/// share a key, so the second call served a curve sampled around the first
/// viewport — leaving the second viewport ~80 % blank.
PlotRenderContext _ctx({required double xMin, required double xMax}) {
  final config = ResolvedConfig().copyWith(
    viewport: vp.ViewportSpec(
      xMin: xMin,
      xMax: xMax,
      yMin: -5,
      yMax: 5,
      lockAspectRatio: false,
    ),
  );
  return PlotRenderContext(config, const PanZoom(), const Size(400, 400));
}

void main() {
  group('cache quantization guard', () {
    test('narrow viewports 0.4 apart do not share a cache entry', () {
      final parser = MathParser();
      final holder = CurveCacheHolder();
      final series = FunctionSeries(expression: 'x');
      const params = PlotParameters.empty;

      // Both viewports are 0.2 wide. Under a 0.5-world-unit bin they
      // quantize to xMin = 0.0 and collide; the overdraw is only 0.2*0.2
      // = 0.04, so the second window is left almost entirely blank.
      final first = CurveSampling.sampleFunction(
        _ctx(xMin: -0.2, xMax: 0.0),
        series,
        parser,
        params,
        holder: holder,
      );
      final second = CurveSampling.sampleFunction(
        _ctx(xMin: 0.2, xMax: 0.4),
        series,
        parser,
        params,
        holder: holder,
      );

      // Fails before the fix: identical() because the keys collided.
      expect(identical(first, second), isFalse);

      // The second curve must actually sample its own window, not the
      // first one's. With a 0.04 overdraw its mathX should span roughly
      // [0.16, 0.44], covering the visible [0.2, 0.4].
      final xsSecond = [
        for (final p in second.points)
          if (p.valid) p.x,
      ];
      expect(xsSecond, isNotEmpty);
      expect(xsSecond.reduce(math.min), lessThanOrEqualTo(0.2));
      expect(xsSecond.reduce(math.max), greaterThanOrEqualTo(0.4));
    });
  });
}
