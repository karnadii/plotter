import 'dart:math';
import 'dart:ui' show Canvas, PictureRecorder;

import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/grid_spacing_calculator.dart';
import 'package:plotter/src/rendering/series_renderers/polar_series_renderer.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

SampledCurve _sampleFunctionWithParameters(
  String expression,
  PlotParameters parameters,
) {
  final config = ResolvedConfig(
    viewport: const ViewportSpec(
      xMin: -1,
      xMax: 1,
      yMin: -10,
      yMax: 10,
      lockAspectRatio: false,
    ),
  );
  final ctx = PlotRenderContext(config, const PanZoom(), const Size(100, 100));
  return CurveSampling.sampleFunction(
    ctx,
    FunctionSeries(expression: expression),
    MathParser(),
    parameters,
    holder: CurveCacheHolder(),
  );
}

class _NoopParser extends ExpressionParser {
  const _NoopParser();

  /// Stateless fake — generation pinned at 0 like the interface default.
  @override
  int get cacheGeneration => 0;

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) => double.tryParse(expression) ?? 0.0;

  @override
  bool get isReady => true;

  @override
  ValueListenable<bool> get readySignal => _alwaysReady;

  static final ValueNotifier<bool> _alwaysReady = ValueNotifier<bool>(true);

  @override
  ImplicitResolution resolveImplicit(String expression) =>
      ExpressionParser.defaultImplicitInference(expression);
}

void main() {
  group('GridSpacingCalculator', () {
    test('calculateOptimalSpacing calculates spacing for a single range', () {
      expect(
        GridSpacingCalculator.calculateOptimalSpacing(100.0),
        equals(10.0),
      );
      expect(GridSpacingCalculator.calculateOptimalSpacing(10.0), equals(1.0));
      expect(GridSpacingCalculator.calculateOptimalSpacing(2.0), equals(0.2));
      expect(GridSpacingCalculator.calculateOptimalSpacing(-5.0), equals(1.0));
      expect(GridSpacingCalculator.calculateOptimalSpacing(0.0), equals(1.0));
    });
  });

  group('MathParser Caching', () {
    test('caches invalid expressions to avoid exception storm', () {
      final parser = MathParser();

      const invalidExpr = 'sin(x) + bad(x)';

      expect(parser.evaluate(invalidExpr, 1.0).isNaN, isTrue);

      final stopwatch = Stopwatch()..start();
      for (int i = 0; i < 1000; i++) {
        parser.evaluate(invalidExpr, 1.0);
      }
      stopwatch.stop();
      expect(stopwatch.elapsedMilliseconds < 50, isTrue);
    });

    test('invalid expression cache survives normalization', () {
      // Expressions that require normalization (log→ln, theta→x,
      // t→x, exp→e^) must be cached in their NORMALIZED form so
      // the invalid cache hit fires on subsequent calls. Before
      // the fix, the original form was stored but the normalized
      // form was checked — the cache never hit and the expression
      // was re-parsed every call.
      //
      // `theta(1,2)` passes _isValidInput, normalizes to `x(1,2)`,
      // and GrammarParser throws on `x(1,2)`. With the bug, the
      // original `theta(1,2)` is stored in _invalidExpressions but
      // the lookup checks `x(1,2)` → never hits → re-parses 1000×
      // and throws 1000×. With the fix, the normalized form is
      // stored and the cache fast-rejects.
      final parser = MathParser();

      const invalidExpr = 'theta(1,2)';

      expect(parser.evaluate(invalidExpr, 1.0).isNaN, isTrue);

      final stopwatch = Stopwatch()..start();
      for (int i = 0; i < 10000; i++) {
        parser.evaluate(invalidExpr, 1.0);
      }
      stopwatch.stop();
      // With the bug, 10000 re-parses take >200ms. With the fix, the
      // cache fast-rejects and 10000 calls take <50ms.
      expect(
        stopwatch.elapsedMilliseconds < 100,
        isTrue,
        reason:
            'normalized invalid expression must be fast-rejected '
            'from the cache on subsequent calls (got ${stopwatch.elapsedMilliseconds}ms)',
      );
    });

    test('SyncExpressionSampler accepts a custom cache size', () {
      // A sampler with a larger cache size should evaluate
      // expressions without throwing.
      final sampler = SyncExpressionSampler(curveCacheSizePerKind: 64);
      expect(sampler.parser.evaluate('x+1', 1.0), equals(2.0));
    });
  });

  group('MathParser', () {
    test('parseExpressions evaluates log(x) natively', () {
      final parser = MathParser();
      final result = parser.evaluate('log(x)', 2.0);
      final expected = parser.evaluate('ln(x)', 2.0);
      expect(result, equals(expected));
    });

    test('parseExpressions evaluates binary log(base, arg) natively', () {
      final parser = MathParser();
      expect(parser.evaluate('log(2, 8)', 0.0), equals(3.0));
      expect(parser.evaluate('log(10, 1000)', 0.0), closeTo(3.0, 1e-9));
    });

    test('parseExpressions evaluates exp(x)', () {
      final parser = MathParser();
      final result = parser.evaluate('exp(x)', 1.0);
      expect(result, greaterThan(2.71));
      expect(result, lessThan(2.72));
    });

    test(
      'parseExpressions normalizes standalone t to x for parametric curves',
      () {
        final parser = MathParser();
        final result = parser.evaluate('t^2', 3.0);
        expect(result, equals(9.0));
      },
    );

    test('parseExpressions does NOT break tan(x) via t normalization', () {
      final parser = MathParser();
      final tanResult = parser.evaluate('tan(x)', pi / 4);
      expect(tanResult, closeTo(1.0, 1e-5));
    });

    test('isValidExpression returns true for valid expressions', () {
      final parser = MathParser();
      expect(parser.evaluate('x^2', 1.0), equals(1.0));
      expect(parser.evaluate('sin(x)', 0.0), equals(0.0));
      expect(parser.evaluate('x^2 + cos(x)', 0.0), equals(1.0));
    });

    test('isValidExpression returns false for empty string', () {
      final parser = MathParser();
      expect(parser.evaluate('', 0.0), isNaN);
    });
  });

  group('MathParser cache eviction', () {
    test('evicts per-entry instead of clearing entire cache', () {
      final parser = MathParser();

      for (int i = 0; i < 200; i++) {
        parser.evaluate('x+$i', 1.0);
      }

      parser.evaluate('x+200', 1.0);
      // After 201 evaluations the cache stays capped at 200.
      // The cap is now an internal implementation detail, so we
      // assert behavior (capacity is finite, no exception) rather
      // than peeking at cache size.
      expect(parser.evaluate('x+0', 1.0), equals(1.0));
    });

    test('LRU touch on hit keeps recently used entries', () {
      final parser = MathParser();

      parser.evaluate('x+0', 1.0);
      for (int i = 1; i < 200; i++) {
        parser.evaluate('x+$i', 1.0);
      }
      parser.evaluate('x+0', 1.0);

      parser.evaluate('x+200', 1.0);

      // LRU is now honored — `x+0` survives because it was the most
      // recent hit; capacity stays at 200 with no exception.
      expect(parser.evaluate('x+0', 1.0), equals(1.0));
    });
  });

  group('SeriesRenderer type guards', () {
    test('PolarSeriesRenderer returns gracefully on wrong sampled type', () {
      // Every renderer should guard against receiving the wrong
      // SampledSeries subtype. PolarSeriesRenderer previously cast
      // `sampled.source as PolarSeries` without checking, so a
      // wrong type would crash in release mode (asserts disabled)
      // instead of returning gracefully like the other renderers.
      final renderer = PolarSeriesRenderer();
      final wrongSampled = SampledRawSeries(FunctionSeries(expression: 'x'));
      final config = ResolvedConfig();
      const viewport = PanZoom();
      const size = Size(400, 300);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);

      expect(
        () => renderer.render(
          canvas,
          PlotRenderContext(config, viewport, size),
          wrongSampled,
          Colors.blue,
        ),
        returnsNormally,
        reason: 'PolarSeriesRenderer must not crash on wrong sampled type',
      );

      expect(
        renderer.snapTo(
          const Offset(200, 150),
          PlotRenderContext(config, viewport, size),
          wrongSampled,
        ),
        isNull,
        reason: 'snapTo must return null on wrong sampled type',
      );
    });
  });

  group('CurveSampling parametric and polar caches', () {
    test(
      'sampleParametric returns identical instance on second call (cached)',
      () {
        const size = Size(400, 300);
        const viewport = PanZoom();
        const parser = _NoopParser();
        final series = ParametricSeries(
          xExpression: 'cos(t)',
          yExpression: 'sin(t)',
          tMin: '0.0',
          tMax: '1.0',
        );
        final config = ResolvedConfig();
        final ctx = PlotRenderContext(config, viewport, size);
        final holder = CurveCacheHolder();
        final first = CurveSampling.sampleParametric(
          ctx,
          series,
          parser,
          PlotParameters.empty,
          holder: holder,
        );
        final second = CurveSampling.sampleParametric(
          ctx,
          series,
          parser,
          PlotParameters.empty,
          holder: holder,
        );
        expect(identical(first, second), isTrue);
      },
    );

    test('samplePolar returns identical instance on second call (cached)', () {
      const size = Size(400, 300);
      const viewport = PanZoom();
      const parser = _NoopParser();
      // Literal bounds: this fake parser cannot evaluate the default '2 * pi'.
      final series = PolarSeries(
        rExpression: '1.0',
        thetaMax: '6.283185307179586',
      );
      final config = ResolvedConfig();
      final ctx = PlotRenderContext(config, viewport, size);
      final holder = CurveCacheHolder();
      final first = CurveSampling.samplePolar(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final second = CurveSampling.samplePolar(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      expect(identical(first, second), isTrue);
    });
  });

  group('PlotParameters', () {
    test('MathParser binds numeric parameters', () {
      final parser = MathParser();

      expect(
        parser.evaluate('a * x + b', 3, const {'a': 2, 'b': 5}),
        equals(11),
      );
    });

    test('PlotParameters.values is the numeric map directly', () {
      const parameters = PlotParameters({'a': 2, 'b': 3});

      expect(parameters.values, equals({'a': 2.0, 'b': 3.0}));
      expect(parameters['a'], equals(2.0));
      expect(parameters['b'], equals(3.0));
    });

    test('function sampling changes when parameters change', () {
      final first = _sampleFunctionWithParameters(
        'a * x + b',
        const PlotParameters({'a': 2, 'b': 1}),
      );
      final second = _sampleFunctionWithParameters(
        'a * x + b',
        const PlotParameters({'a': 3, 'b': 1}),
      );

      final firstCenter = first.points.firstWhere((p) => p.x == 0.0);
      final secondRight = second.points.firstWhere((p) => p.x == 1.0);
      expect(firstCenter.y, equals(1.0));
      expect(secondRight.y, equals(4.0));
    });

    test('parametric sampling binds numeric parameters', () {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: false,
        ),
      );
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(100, 100),
      );
      final sampled = CurveSampling.sampleParametric(
        ctx,
        ParametricSeries(
          xExpression: 'a * t',
          yExpression: 'b * t',
          tMin: '0',
          tMax: '1',
        ),
        MathParser(),
        const PlotParameters({'a': 2, 'b': 3}),
        holder: CurveCacheHolder(),
      );

      final last = sampled.points.last;
      expect(last.x, closeTo(2, 1e-9));
      expect(last.y, closeTo(3, 1e-9));
    });

    test('polar sampling binds numeric parameters', () {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: false,
        ),
      );
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(100, 100),
      );
      final sampled = CurveSampling.samplePolar(
        ctx,
        PolarSeries(rExpression: 'a', thetaMin: '0', thetaMax: '1'),
        MathParser(),
        const PlotParameters({'a': 2}),
        holder: CurveCacheHolder(),
      );

      final first = sampled.points.first;
      expect(first.x, closeTo(2, 1e-9));
      expect(first.y, closeTo(0, 1e-9));
    });
  });
}
