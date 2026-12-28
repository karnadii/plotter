import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Eviction is byte-weighted, not entry-counted. One
/// implicit/contour grid (≈140×140 doubles on a 400px canvas) outweighs
/// several curves; when the holder is over budget the heavy grid cache
/// must shed first while cheap curves are retained.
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
  group('byte-weighted eviction', () {
    test('heavy grid sheds first, cheap curves retained', () {
      final parser = MathParser();
      final ctx = _ctx();
      // Count caps stay out of the way (8 entries vs maxTotal 8): only
      // the weight budget can trigger eviction here.
      final holder = CurveCacheHolder(maxPerKind: 8, maxTotal: 8);
      for (var i = 0; i < 5; i++) {
        CurveSampling.sampleFunction(
          ctx,
          FunctionSeries(expression: 'x + $i'),
          parser,
          PlotParameters.empty,
          holder: holder,
        );
      }
      expect(holder.functionCache.length, 5);
      for (var i = 0; i < 3; i++) {
        CurveSampling.sampleImplicit(
          ctx,
          ImplicitSeries(expression: 'x^2 + y^2 = ${9 + i}'),
          parser,
          PlotParameters.empty,
          holder: holder,
        );
      }
      // Pre-fix (count-only): all 8 entries fit under maxTotal 8, so the
      // ~20k-cell grids stay. Post-fix: holder is over its weight budget
      // and the grid cache — the heaviest — sheds first until it holds.
      expect(
        holder.implicitCache.length,
        1,
        reason: 'heaviest cache must shed first under weight pressure',
      );
      expect(holder.functionCache.length, 5);
    });

    test('single heavy entry is never evicted onto an empty holder', () {
      final parser = MathParser();
      final ctx = _ctx();
      // Budget (2 worst-case curves) is smaller than one grid: without
      // the keep-last guard the grid would thrash every frame.
      final holder = CurveCacheHolder(maxPerKind: 2, maxTotal: 2);
      CurveSampling.sampleImplicit(
        ctx,
        ImplicitSeries(expression: 'x^2 + y^2 = 9'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      // The grid alone outweighs the whole budget; evicting it would
      // thrash every frame, so the last entry always stands.
      expect(holder.implicitCache.length, 1);
    });

    test('per-kind count caps still rule curve-only workloads', () {
      final parser = MathParser();
      final ctx = _ctx();
      final holder = CurveCacheHolder(maxPerKind: 2, maxTotal: 1000);
      for (var i = 0; i < 4; i++) {
        CurveSampling.sampleFunction(
          ctx,
          FunctionSeries(expression: 'x + $i'),
          parser,
          PlotParameters.empty,
          holder: holder,
        );
      }
      expect(holder.functionCache.length, 2);
    });

    test('totalWeight tracks cached bytes in doubles', () {
      final parser = MathParser();
      final ctx = _ctx();
      final holder = CurveCacheHolder();
      expect(holder.totalWeight, 0);
      CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: 'x'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final afterCurve = holder.totalWeight;
      expect(afterCurve, greaterThan(0));
      CurveSampling.sampleImplicit(
        ctx,
        ImplicitSeries(expression: 'x^2 + y^2 = 9'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      // One grid outweighs one curve by an order of magnitude.
      expect(holder.totalWeight - afterCurve, greaterThan(afterCurve));
    });
  });
}
