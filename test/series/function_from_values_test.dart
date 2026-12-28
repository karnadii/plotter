// Guard tests for FunctionSeries.fromSampledValues.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

PlotRenderContext _ctx() => PlotRenderContext(
  ResolvedConfig(
    viewport: const vp.ViewportSpec(
      xMin: -1,
      xMax: 5,
      yMin: -5,
      yMax: 10,
      lockAspectRatio: false,
    ),
  ),
  const PanZoom(),
  const Size(600, 400),
);

double _yAt(SampledCurve curve, double x) {
  var best = double.infinity;
  var y = double.nan;
  for (final p in curve.points) {
    if (!p.valid) continue;
    final d = (p.x - x).abs();
    if (d < best) {
      best = d;
      y = p.y;
    }
  }
  return y;
}

void main() {
  group('FunctionSeries.fromSampledValues', () {
    test('generates a piecewise-linear expression sampled by the parser', () {
      final series = FunctionSeries.fromSampledValues(const [
        Offset(4, 2),
        Offset(0, 0),
        Offset(2, 4),
      ]);
      expect(series.expressions, hasLength(1));
      expect(series.xMin, '0.0');
      expect(series.xMax, '4.0');

      final curve = CurveSampling.sampleFunction(
        _ctx(),
        series,
        MathParser(),
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      expect(
        _yAt(curve, 1),
        closeTo(2, 0.1),
        reason: 'midpoint of (0,0)-(2,4)',
      );
      expect(
        _yAt(curve, 3),
        closeTo(3, 0.1),
        reason: 'midpoint of (2,4)-(4,2)',
      );
    });

    test('drops non-finite samples and collapses duplicate x values', () {
      final series = FunctionSeries.fromSampledValues([
        const Offset(double.nan, 0),
        const Offset(0, 0),
        const Offset(0, 9),
        const Offset(2, 4),
        const Offset(double.infinity, 1),
      ]);
      expect(series.xMin, '0.0');
      final curve = CurveSampling.sampleFunction(
        _ctx(),
        series,
        MathParser(),
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      // The duplicate x=0 kept the last value (9), so the first segment
      // descends from 9 to 4: at x=1 the interpolation is 6.5.
      expect(_yAt(curve, 1), closeTo(6.5, 0.1));
    });

    test('single finite sample becomes a constant function', () {
      final series = FunctionSeries.fromSampledValues(const [Offset(1, 3)]);
      expect(series.expressions.single, '{3.0}');
      expect(series.xMin, isNull);
      expect(series.xMax, isNull);
    });

    test('throws when no finite samples remain', () {
      expect(
        () => FunctionSeries.fromSampledValues(const [Offset(double.nan, 0)]),
        throwsArgumentError,
      );
    });

    test('honors a custom independent variable in generated bounds', () {
      final series = FunctionSeries.fromSampledValues(
        const [Offset(0, 0), Offset(2, 4)],
        variable: 't',
        label: 'interp',
      );
      expect(series.expressions.single, contains('t <= 2.0'));
      expect(series.variable, 't');
      expect(series.label, 'interp');
    });
  });
}
