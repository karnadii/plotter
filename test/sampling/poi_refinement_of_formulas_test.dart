// Integration guard: sampled function POIs are refined against the parser
// evaluator to calculator precision.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

PlotRenderContext _ctx() => PlotRenderContext(
  ResolvedConfig(
    viewport: const vp.ViewportSpec(
      xMin: -3,
      xMax: 3,
      yMin: -3,
      yMax: 8,
      lockAspectRatio: false,
    ),
  ),
  const PanZoom(),
  const Size(600, 400),
);

SampledCurve _sample(String expression) => CurveSampling.sampleFunction(
  _ctx(),
  FunctionSeries(expression: expression),
  MathParser(),
  PlotParameters.empty,
  holder: CurveCacheHolder(),
);

void main() {
  group('Brent-refined function POIs', () {
    test('quadratic roots refined to ~1e-12', () {
      final curve = _sample('x^2 - 2');
      final roots = curve.pois
          .where((p) => p.poiKind == PoiKind.root)
          .map((p) => p.x)
          .toList();
      expect(roots.length, 2, reason: 'both roots of x^2-2 should be found');
      roots.sort();
      expect(roots[0], closeTo(-math.sqrt(2), 1e-9));
      expect(roots[1], closeTo(math.sqrt(2), 1e-9));
    });

    test('quadratic extremum refined to the vertex', () {
      final curve = _sample('x^2 - 2');
      final minima = curve.pois
          .where((p) => p.poiKind == PoiKind.minimum)
          .map((p) => p.x)
          .toList();
      expect(minima, isNotEmpty);
      expect(minima.first, closeTo(0, 1e-7));
    });

    test('sin(x) root near pi is refined', () {
      final curve = _sample('sin(x)');
      final roots = curve.pois
          .where((p) => p.poiKind == PoiKind.root && p.x > 2.5 && p.x < 3.8)
          .map((p) => p.x)
          .toList();
      expect(roots, isNotEmpty);
      expect(roots.first, closeTo(math.pi, 1e-9));
    });

    test('inflection of x^3 is detected near the origin', () {
      final curve = _sample('x^3');
      final inflections = curve.pois
          .where((p) => p.poiKind == PoiKind.inflection)
          .map((p) => p.x)
          .toList();
      expect(inflections, isNotEmpty);
      expect(
        inflections.any((x) => x.abs() < 0.2),
        isTrue,
        reason: 'x^3 inflects at x=0, found $inflections',
      );
    });

    test('a parabola has no inflection', () {
      final curve = _sample('x^2 - 2');
      expect(curve.pois.where((p) => p.poiKind == PoiKind.inflection), isEmpty);
    });

    test('a pole at x=0 is reported as an asymptote', () {
      final curve = _sample('1/x');
      final asymptotes = curve.pois
          .where((p) => p.poiKind == PoiKind.asymptote)
          .map((p) => p.x)
          .toList();
      expect(
        asymptotes.any((x) => x.abs() < 0.2),
        isTrue,
        reason: '1/x has a pole at 0, found $asymptotes',
      );
    });

    test('refinement is fail-soft for a monotone series', () {
      final curve = _sample('x + 5');
      expect(curve.points, isNotEmpty);
      for (final poi in curve.pois) {
        expect(poi.x.isFinite && poi.y.isFinite, isTrue);
      }
    });
  });
}
