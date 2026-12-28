import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Sync grid samplers must survive a custom parser that
/// throws. The default parser never throws (it returns NaN), but the
/// [ExpressionParser] seam is host-implemented and a throwing host
/// parser must degrade per-cell to NaN/gaps — not abort the frame.
class _FlakyParser extends ExpressionParser {
  /// Stateless fake — generation pinned at 0 like the interface default.
  @override
  int get cacheGeneration => 0;

  @override
  bool get isReady => true;

  @override
  ValueListenable<bool> get readySignal => ExpressionParser.alwaysReady;

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) {
    if (x > 0) throw StateError('host parser boom at x=$x');
    return 1.0;
  }

  @override
  ImplicitResolution resolveImplicit(String expression) =>
      ExpressionParser.defaultImplicitInference(expression);
}

PlotSampleRequest _request(PlotSeries series) => PlotSampleRequest(
  spec: PlotSpec(series: [series]),
  config: ResolvedConfig().copyWith(
    viewport: const vp.ViewportSpec(
      xMin: -5,
      xMax: 5,
      yMin: -5,
      yMax: 5,
      lockAspectRatio: false,
    ),
  ),
  panZoom: const PanZoom(),
  size: const Size(400, 400),
  revision: 0,
);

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
  group('throwing custom parser degrades to gaps (N15)', () {
    test('heatmap frame survives with NaN cells', () async {
      final frame = await SyncExpressionSampler(parser: _FlakyParser())
          .sample(_request(HeatmapSeries(expression: 'x + y', resolution: 10)));
      final heat = frame.series.first as SampledHeatmapSeries;
      expect(heat.grid.values.any((z) => z.isNaN), isTrue);
      expect(heat.grid.values.any((z) => z == 1.0), isTrue);
    });

    test('vector field frame survives with skipped cells', () async {
      final frame = await SyncExpressionSampler(parser: _FlakyParser()).sample(
        _request(VectorFieldSeries(dxExpression: '1', dyExpression: '0')),
      );
      final field = frame.series.first as SampledVectorFieldSeries;
      expect(field.samples.isNotEmpty, isTrue);
      expect(field.samples.every((s) => s.x <= 0), isTrue);
    });

    test('slope field frame survives field and trajectories', () async {
      final frame = await SyncExpressionSampler(parser: _FlakyParser()).sample(
        _request(
          SlopeFieldSeries(
            expression: '1',
            resolution: 6,
            initialConditions: const [Offset(-1, 1)],
          ),
        ),
      );
      final slope = frame.series.first as SampledSlopeFieldSeries;
      expect(slope.field.isNotEmpty, isTrue);
      expect(slope.trajectories.isNotEmpty, isTrue);
    });

    test('implicit grid survives with NaN cells', () {
      final sampled = CurveSampling.sampleImplicit(
        _ctx(),
        ImplicitSeries(expression: 'x^2 + y^2 = 9'),
        _FlakyParser(),
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      expect(sampled.grid.values.any((v) => v.isNaN), isTrue);
      expect(sampled.grid.values.any((v) => v == 1.0), isTrue);
    });
  });
}
