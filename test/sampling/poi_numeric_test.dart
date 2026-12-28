import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// POI numerics batch guards.
///
/// Intersection hits must interpolate y at the crossing on each
/// curve (not average the four bracketing endpoints), and zero gaps
/// must anchor at most one hit (no double-hits on touches).
/// Extrema must sit on the parabolic vertex (not the grid sample
/// before the sign change), and flat-top runs must report a plateau
/// maximum (not vanish).
PlotRenderContext _ctx(double xMin, double xMax, double yMin, double yMax) {
  final viewport = vp.ViewportSpec(
    xMin: xMin,
    xMax: xMax,
    yMin: yMin,
    yMax: yMax,
    lockAspectRatio: false,
  );
  final config = ResolvedConfig().copyWith(viewport: viewport);
  return PlotRenderContext(config, const PanZoom(), const Size(400, 400));
}

SampledCurve _function(String expression, PlotRenderContext ctx) =>
    CurveSampling.sampleFunction(
      ctx,
      FunctionSeries(expression: expression),
      MathParser(),
      PlotParameters.empty,
      holder: CurveCacheHolder(),
    );

void main() {
  group('intersection hits', () {
    test('crossing y is interpolated, not endpoint-averaged', () {
      // a: y = 2x through (0,0)-(2,4); b: y = 1. Crossing at (0.5, 1).
      // Endpoint average gives (0+4+1+1)/4 = 1.5; interpolation gives 1.
      final a = SampledCurve(
        const [
          SampledPoint(x: 0, y: 0, valid: true),
          SampledPoint(x: 2, y: 4, valid: true),
        ],
        const [0],
      );
      final b = SampledCurve(
        const [
          SampledPoint(x: 0, y: 1, valid: true),
          SampledPoint(x: 2, y: 1, valid: true),
        ],
        const [0],
      );
      final hits = CurveSampling.sampleIntersections(a, b, xMin: -1, xMax: 3);
      expect(hits, hasLength(1));
      expect(hits.first.x, closeTo(0.5, 1e-12));
      expect(hits.first.y, closeTo(1.0, 1e-12));
      expect(hits.first.poiKind, PoiKind.intersection);
    });

    test('touching curves report one hit, not two', () {
      // a dips to exactly 0 at x=1 and back up; b is y=0. Gaps:
      // +1, 0, +1 — one touch, one hit.
      SampledCurve line(List<double> ys) => SampledCurve(
        [
          for (var i = 0; i < ys.length; i++)
            SampledPoint(x: i.toDouble(), y: ys[i], valid: true),
        ],
        const [0],
      );
      final hits = CurveSampling.sampleIntersections(
        line(const [1.0, 0.0, 1.0]),
        line(const [0.0, 0.0, 0.0]),
        xMin: -1,
        xMax: 3,
      );
      expect(hits, hasLength(1));
      expect(hits.first.x, closeTo(1.0, 1e-12));
    });
  });

  group('extremum placement', () {
    test('parabola minimum sits on the vertex, not the grid', () {
      // Asymmetric viewport so no grid sample lands on x=0: the vertex
      // falls between samples and only interpolation can recover it.
      final curve = _function('x^2', _ctx(-2, 1.7, -1, 5));
      final minima = curve.pois
          .where((p) => p.poiKind == PoiKind.minimum)
          .toList();
      expect(minima, isNotEmpty);
      // Exact quadratic: parabolic interpolation recovers the vertex
      // to float dust. Grid-locked code reports the sample before the
      // sign change, ~half a step off.
      expect(minima.first.x.abs(), lessThan(1e-9));
      expect(minima.first.y, closeTo(0.0, 1e-9));
    });

    test('flat-top run reports a plateau maximum at its center', () {
      // Triangle with a flat top at y=1 over x in [-1, 1]: zero-slope
      // run with rising trend before and falling trend after.
      final curve = _function(
        '{x < -1: x + 2; x > 1: 2 - x; 1}',
        _ctx(-3, 3, -1, 3),
      );
      final maxima = curve.pois
          .where((p) => p.poiKind == PoiKind.maximum)
          .toList();
      // Grid-locked code sees +→0→− and reports nothing.
      expect(maxima, hasLength(1));
      expect(maxima.first.y, equals(1.0));
      expect(maxima.first.x.abs(), lessThan(0.05));
    });
  });
}
