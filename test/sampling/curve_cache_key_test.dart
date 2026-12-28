import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Cache keys must distinguish predicate/clip/operator variants.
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

void main() {
  group('CurveSampling cache keys', () {
    test('function: different domainPredicates do not share cache entries', () {
      // NOTE: MathParser has no comparison operators (`>` etc.
      // evaluate to NaN and drop every sample). Predicates use the
      // sign-proxy idiom from restricted_domain_test.dart: `x + abs(x)`
      // is nonzero iff x > 0; `x - abs(x)` iff x < 0.
      // Both samples share ONE holder: before the fix they collided
      // on the same key and the second call served the first curve.
      final parser = MathParser();
      final ctx = _ctx();
      final holder = CurveCacheHolder();
      List<double> validXs(String predicate) {
        final s = CurveSampling.sampleFunction(
          ctx,
          FunctionSeries(expression: 'x', domainPredicate: predicate),
          parser,
          PlotParameters.empty,
          holder: holder,
        );
        return [
          for (final p in s.points)
            if (p.valid) p.x,
        ];
      }

      final rightXs = validXs('x + abs(x)');
      final leftXs = validXs('x - abs(x)');
      expect(rightXs, isNotEmpty, reason: 'right half must sample');
      expect(leftXs, isNotEmpty, reason: 'left half must sample');
      expect(rightXs.every((x) => x > 0), isTrue);
      // Fails before fix: stale cache hit returns the right-half curve.
      expect(leftXs.every((x) => x < 0), isTrue);
    });

    test('function: predicate-only param participates in the key', () {
      // Predicate `x - a + abs(x - a)` is nonzero iff x > a. Animating `a`
      // must invalidate the cache even though `a` never appears in `x`.
      final parser = MathParser();
      final ctx = _ctx();
      final holder = CurveCacheHolder();
      int validCount(double a) {
        final s = CurveSampling.sampleFunction(
          ctx,
          FunctionSeries(
            expression: 'x',
            domainPredicate: 'x - a + abs(x - a)',
          ),
          parser,
          PlotParameters({'a': a}),
          holder: holder,
        );
        return s.points.where((p) => p.valid).length;
      }

      final at1 = validCount(1.0);
      final at4 = validCount(4.0);
      expect(at1, isNot(0));
      // Fails before fix: `a` was filtered out of the key, so the a=4
      // call served the stale a=1 curve.
      expect(at4, isNot(at1));
    });

    test('implicit: = vs <= produce distinct operators, not a cache hit', () {
      final parser = MathParser();
      final ctx = _ctx();
      final holder = CurveCacheHolder();
      final eq = CurveSampling.sampleImplicit(
        ctx,
        ImplicitSeries(expression: 'x^2 + y^2 = 9'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final le = CurveSampling.sampleImplicit(
        ctx,
        ImplicitSeries(expression: 'x^2 + y^2 <= 9'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      expect(eq.operator, ImplicitOperator.equals);
      expect(le.operator, ImplicitOperator.lessEqual);
      // Pin the actual contract: distinct keys must not serve a cache hit.
      expect(identical(eq, le), isFalse);
    });
  });
}
