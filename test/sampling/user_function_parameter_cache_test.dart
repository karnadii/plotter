// Regression: a parameter referenced only through a host-defined function
// body (`f(x) = a*x`, series `f(x)`) must invalidate cached curves when it
// changes. The cache key used to be filtered by regex-matching parameter
// names against the *raw* series string, which never mentions `a`.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

PlotSampleRequest _request(
  PlotSpec spec,
  double a, {
  int revision = 0,
  PlotSamplingPhase phase = PlotSamplingPhase.settled,
}) => PlotSampleRequest(
  spec: spec,
  config: ResolvedConfig().copyWith(
    viewport: const ViewportSpec(xMin: -5, xMax: 5, yMin: -5, yMax: 5),
  ),
  panZoom: const PanZoom(),
  size: const Size(400, 300),
  revision: revision,
  parameters: PlotParameters({'a': a}),
  phase: phase,
);

double _yAt(SampledCurve curve, double x) {
  final valid = curve.points.where((p) => p.valid).toList();
  valid.sort((p, q) => (p.x - x).abs().compareTo((q.x - x).abs()));
  return valid.first.y;
}

Future<double> _sampleY(
  SyncExpressionSampler sampler,
  PlotSeries series,
  double a,
  int revision,
) async {
  final frame = await sampler.sample(
    _request(PlotSpec(series: [series]), a, revision: revision),
  );
  return _yAt((frame.series.single as SampledCurveSeries).curve, 1.0);
}

void main() {
  group('parameters referenced through user functions', () {
    test(
      'function series re-samples when only the function body uses a',
      () async {
        final parser = MathParser()..defineFunction('f', body: 'a*x');
        final sampler = SyncExpressionSampler(parser: parser);
        final series = FunctionSeries(expression: 'f(x)');

        expect(await _sampleY(sampler, series, 1, 1), closeTo(1, 1e-6));
        expect(
          await _sampleY(sampler, series, 5, 2),
          closeTo(5, 1e-6),
          reason: 'changing `a` must not serve the curve cached for a = 1',
        );
      },
    );

    test('parametric series re-samples through a user function', () async {
      final parser = MathParser()..defineFunction('g', body: 'a*x');
      final sampler = SyncExpressionSampler(parser: parser);
      final series = ParametricSeries(
        xExpression: 't',
        yExpression: 'g(t)',
        tMin: '0',
        tMax: '3',
      );

      expect(await _sampleY(sampler, series, 1, 1), closeTo(1, 1e-2));
      expect(await _sampleY(sampler, series, 5, 2), closeTo(5, 1e-2));
    });

    test('unreferenced parameters still hit the cache', () async {
      final parser = MathParser()..defineFunction('f', body: 'a*x');
      final sampler = SyncExpressionSampler(parser: parser);
      final series = FunctionSeries(expression: 'f(x)');

      Future<SampledCurve> sampleWith(
        Map<String, double> params,
        int rev,
      ) async {
        final request = PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: _request(PlotSpec(series: [series]), 1).config,
          panZoom: const PanZoom(),
          size: const Size(400, 300),
          revision: rev,
          parameters: PlotParameters(params),
        );
        final frame = await sampler.sample(request);
        return (frame.series.single as SampledCurveSeries).curve;
      }

      final first = await sampleWith({'a': 2, 'unrelated': 1}, 1);
      final second = await sampleWith({'a': 2, 'unrelated': 99}, 2);
      expect(
        identical(first, second),
        isTrue,
        reason: 'an unreferenced parameter must not bust the curve cache',
      );
    });
  });
}
