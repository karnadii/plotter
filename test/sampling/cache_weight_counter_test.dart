import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// [CurveCacheHolder.totalWeight] is a running
/// incremental counter, so it must track every insert/evict exactly.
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

int _curveWeight(SampledCurve curve) =>
    curve.points.length * CurveCacheHolder.doublesPerCurvePoint +
    curve.segmentStarts.length;

void main() {
  group('incremental weight counter', () {
    test('empty holder weighs zero', () {
      expect(CurveCacheHolder().totalWeight, 0);
    });

    test('function insert charges points plus segments', () {
      final holder = CurveCacheHolder();
      final parser = MathParser();
      final before = holder.totalWeight;
      final curve = CurveSampling.sampleFunction(
        _ctx(),
        FunctionSeries(expression: 'x'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      expect(holder.totalWeight - before, _curveWeight(curve));
      expect(holder.totalWeight, greaterThan(0));
    });

    test('cache hit is weight-neutral', () {
      final holder = CurveCacheHolder();
      final parser = MathParser();
      final ctx = _ctx();
      final series = FunctionSeries(expression: 'x');
      CurveSampling.sampleFunction(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final settled = holder.totalWeight;
      CurveSampling.sampleFunction(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      expect(holder.totalWeight, settled);
    });

    test('per-kind eviction credits the evicted curve', () {
      final holder = CurveCacheHolder(maxPerKind: 1, maxTotal: 1000);
      final parser = MathParser();
      final ctx = _ctx();
      CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: 'x'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final second = CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: 'x + 1'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      expect(holder.functionCache.length, 1);
      expect(holder.totalWeight, _curveWeight(second));
    });

    test('grid insert charges exact cells', () {
      final holder = CurveCacheHolder();
      final parser = MathParser();
      final before = holder.totalWeight;
      final sampled = CurveSampling.sampleImplicit(
        _ctx(),
        ImplicitSeries(expression: 'x^2 + y^2 = 1'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      expect(holder.totalWeight - before, sampled.grid.values.length);
    });

    test('weight-based shedding keeps the counter consistent', () {
      // Tight caps: inserting past both caps must shed and the running
      // counter must still match the surviving entries (here: exactly
      // the last curve, everything else evicted).
      final holder = CurveCacheHolder(maxPerKind: 1, maxTotal: 1);
      final parser = MathParser();
      final ctx = _ctx();
      CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: 'x'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final last = CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: 'x + 2'),
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      expect(holder.totalLength, 1);
      expect(holder.totalWeight, _curveWeight(last));
    });
  });
}
