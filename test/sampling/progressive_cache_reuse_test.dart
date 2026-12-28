// Interactive (progressive) frames key their sampler caches relative to the
// viewport range, so a continuous pan/zoom reuses the entry sampled a few
// frames earlier. Settled frames keep their exact keys.
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

const _size = Size(800, 600);

class _CountingParser extends ExpressionParser {
  final _inner = MathParser();
  int evals = 0;

  @override
  int get cacheGeneration => _inner.cacheGeneration;

  @override
  bool get isReady => _inner.isReady;

  @override
  ValueListenable<bool> get readySignal => _inner.readySignal;

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) {
    evals++;
    return _inner.evaluate(expression, x);
  }

  @override
  ImplicitResolution resolveImplicit(String expression) =>
      _inner.resolveImplicit(expression);
}

PlotSampleRequest _request(
  PlotSeries series, {
  required double xMin,
  required double xMax,
  double yMin = -5,
  double yMax = 5,
  PlotSamplingPhase phase = PlotSamplingPhase.interactive,
  int revision = 0,
}) => PlotSampleRequest(
  spec: PlotSpec(series: [series]),
  config: ResolvedConfig().copyWith(
    viewport: ViewportSpec(
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
      lockAspectRatio: false,
    ),
  ),
  panZoom: const PanZoom(),
  size: _size,
  revision: revision,
  phase: phase,
);

Future<SampledSeries> _sample(
  SyncExpressionSampler sampler,
  PlotSeries series, {
  required double xMin,
  required double xMax,
  double yMin = -5,
  double yMax = 5,
  PlotSamplingPhase phase = PlotSamplingPhase.interactive,
  required int revision,
}) async {
  final frame = await sampler.sample(
    _request(
      series,
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
      phase: phase,
      revision: revision,
    ),
  );
  return frame.series.single;
}

SampledCurve _curve(SampledSeries s) => (s as SampledCurveSeries).curve;

void main() {
  final fn = FunctionSeries(expression: 'sin(x)');
  final param = ParametricSeries(
    xExpression: 'cos(t)',
    yExpression: 'sin(2*t)',
    tMin: '0',
    tMax: '2*pi',
  );
  final polar = PolarSeries(rExpression: '1 + 0.3*cos(5*theta)');

  group('progressive frames reuse samples across small pans', () {
    for (final (name, series) in [
      ('function', fn),
      ('parametric', param),
      ('polar', polar),
    ]) {
      test('$name: a 1% window shift hits the cache', () async {
        final sampler = SyncExpressionSampler();
        final a = await _sample(
          sampler,
          series,
          xMin: -5,
          xMax: 5,
          revision: 1,
        );
        final b = await _sample(
          sampler,
          series,
          xMin: -4.9,
          xMax: 5.1,
          yMin: -4.95,
          yMax: 5.05,
          revision: 2,
        );
        expect(identical(_curve(a), _curve(b)), isTrue);
      });

      test('$name: a sub-bin zoom stays in the same bin', () async {
        final sampler = SyncExpressionSampler();
        final a = await _sample(
          sampler,
          series,
          xMin: -5,
          xMax: 5,
          revision: 1,
        );
        final b = await _sample(
          sampler,
          series,
          xMin: -5.025,
          xMax: 5.025,
          yMin: -5.025,
          yMax: 5.025,
          revision: 2,
        );
        expect(identical(_curve(a), _curve(b)), isTrue);
      });

      test('$name: a large pan is a miss', () async {
        final parser = _CountingParser();
        final sampler = SyncExpressionSampler(parser: parser);
        await _sample(sampler, series, xMin: -5, xMax: 5, revision: 1);
        final afterFirst = parser.evals;
        await _sample(sampler, series, xMin: 0, xMax: 10, revision: 2);
        expect(parser.evals, greaterThan(afterFirst));
      });

      test('$name: a 2x zoom is a miss', () async {
        final parser = _CountingParser();
        final sampler = SyncExpressionSampler(parser: parser);
        await _sample(sampler, series, xMin: -5, xMax: 5, revision: 1);
        final afterFirst = parser.evals;
        await _sample(
          sampler,
          series,
          xMin: -2.5,
          xMax: 2.5,
          yMin: -2.5,
          yMax: 2.5,
          revision: 2,
        );
        expect(parser.evals, greaterThan(afterFirst));
      });
    }

    test('implicit grid: a 1% shift hits, a large pan misses', () async {
      final sampler = SyncExpressionSampler();
      final implicit = ImplicitSeries(expression: 'x^2 + y^2 - 4');
      final a = await _sample(
        sampler,
        implicit,
        xMin: -5,
        xMax: 5,
        revision: 1,
      );
      final near = await _sample(
        sampler,
        implicit,
        xMin: -4.9,
        xMax: 5.1,
        revision: 2,
      );
      final far = await _sample(
        sampler,
        implicit,
        xMin: 2,
        xMax: 12,
        revision: 3,
      );
      expect(identical(a, near), isTrue);
      expect(identical(a, far), isFalse);
    });

    test('a hit still covers the shifted visible window', () async {
      // The reused curve was sampled around the first window; the overdraw
      // margin must cover the worst-case shift one bin allows.
      final sampler = SyncExpressionSampler();
      final first = await _sample(sampler, fn, xMin: -5, xMax: 5, revision: 1);
      final shifted = await _sample(
        sampler,
        fn,
        xMin: -4.8,
        xMax: 5.2,
        revision: 2,
      );
      expect(
        identical(_curve(first), _curve(shifted)),
        isTrue,
        reason: 'the shift must land in the same bin for this to test a hit',
      );
      final xs = _curve(shifted).points.where((p) => p.valid).map((p) => p.x);
      expect(xs.reduce((a, b) => a < b ? a : b), lessThanOrEqualTo(-4.8));
      expect(xs.reduce((a, b) => a > b ? a : b), greaterThanOrEqualTo(5.2));
    });
  });

  group('settled frames keep exact keys', () {
    test('parametric: a 1% shift still resamples', () async {
      final parser = _CountingParser();
      final sampler = SyncExpressionSampler(parser: parser);
      await _sample(
        sampler,
        param,
        xMin: -5,
        xMax: 5,
        phase: PlotSamplingPhase.settled,
        revision: 1,
      );
      final afterFirst = parser.evals;
      await _sample(
        sampler,
        param,
        xMin: -4.9,
        xMax: 5.1,
        phase: PlotSamplingPhase.settled,
        revision: 2,
      );
      expect(parser.evals, greaterThan(afterFirst));
    });

    test('interactive and settled never share an entry', () async {
      final sampler = SyncExpressionSampler();
      final a = await _sample(sampler, fn, xMin: -5, xMax: 5, revision: 1);
      final b = await _sample(
        sampler,
        fn,
        xMin: -5,
        xMax: 5,
        phase: PlotSamplingPhase.settled,
        revision: 2,
      );
      expect(identical(_curve(a), _curve(b)), isFalse);
    });
  });
}
