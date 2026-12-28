import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// The cache key carries the parser's state
/// generation so stateful parsers invalidate on rebinding.
PlotRenderContext _ctx() {
  const viewport = vp.ViewportSpec(
    xMin: -5,
    xMax: 5,
    yMin: -5,
    yMax: 5,
    lockAspectRatio: false,
  );
  final config = ResolvedConfig().copyWith(viewport: viewport);
  return PlotRenderContext(config, const PanZoom(), const Size(400, 400));
}

/// Stateful fake: evaluates `x + gen` and reports its generation.
class _GenParser extends ExpressionParser {
  int gen = 0;

  @override
  int get cacheGeneration => gen;

  @override
  bool get isReady => true;

  @override
  ValueListenable<bool> get readySignal => ExpressionParser.alwaysReady;

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) => x + gen;

  @override
  ImplicitResolution resolveImplicit(String expression) => (
    operator: ImplicitOperator.equals,
    rewrittenExpression: expression,
    operatorExplicit: false,
  );
}

void main() {
  group('cache generation invalidation', () {
    test('stateless parsers default to generation 0', () {
      expect(MathParser().cacheGeneration, 0);
    });

    test('generation bump invalidates the cached curve', () {
      final holder = CurveCacheHolder();
      final parser = _GenParser();
      final ctx = _ctx();
      final series = FunctionSeries(expression: 'x');

      final first = CurveSampling.sampleFunction(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final firstYs = [
        for (final p in first.points)
          if (p.valid) p.y,
      ];
      expect(firstYs, isNotEmpty);

      // Same holder, same identity — without the generation in the key
      // this would serve the stale gen-0 curve.
      parser.gen = 1;
      final second = CurveSampling.sampleFunction(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final secondYs = [
        for (final p in second.points)
          if (p.valid) p.y,
      ];
      expect(secondYs, isNotEmpty);
      for (var i = 0; i < firstYs.length; i++) {
        expect(secondYs[i], closeTo(firstYs[i] + 1, 1e-12));
      }
    });

    test('same generation still hits the cache', () {
      final holder = CurveCacheHolder();
      final parser = _GenParser();
      final ctx = _ctx();
      final series = FunctionSeries(expression: 'x');

      final first = CurveSampling.sampleFunction(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final second = CurveSampling.sampleFunction(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      expect(identical(second, first), isTrue);
    });
  });
}
