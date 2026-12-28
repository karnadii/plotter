import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Implicit/contour grids accept a resolution override so
/// hosts can resolve world-scale features the pixels-only sizing
/// (canvas/4, capped at 300) misses when zoomed out. Null keeps the
/// pixel behavior; out-of-range overrides fail loud in the ctors.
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
  group('grid resolution override', () {
    test('implicit honors resolution', () {
      final sampled = CurveSampling.sampleImplicit(
        _ctx(),
        ImplicitSeries(expression: 'x^2 + y^2 = 9', resolution: 40),
        MathParser(),
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      expect(sampled.grid.columns, 40);
      expect(sampled.grid.rows, 40);
      expect(sampled.grid.values.length, 40 * 40);
    });

    test('contour honors resolution', () {
      final sampled = CurveSampling.sampleContour(
        _ctx(),
        ContourSeries(expression: 'x^2 + y^2', resolution: 48),
        MathParser(),
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      expect(sampled.grid.columns, 48);
      expect(sampled.grid.rows, 48);
      expect(sampled.grid.values.length, 48 * 48);
    });

    test('null override keeps pixel-derived sizing', () {
      final implicit = CurveSampling.sampleImplicit(
        _ctx(),
        ImplicitSeries(expression: 'x^2 + y^2 = 9'),
        MathParser(),
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      // 400px canvas → 400*1.4/4 = 140 cells per axis.
      expect(implicit.grid.columns, 140);
      expect(implicit.grid.rows, 140);
    });

    test('out-of-range overrides throw', () {
      expect(
        () => ImplicitSeries(expression: 'x', resolution: 5),
        throwsArgumentError,
      );
      expect(
        () => ImplicitSeries(expression: 'x', resolution: 1000),
        throwsArgumentError,
      );
      expect(
        () => ContourSeries(expression: 'x', resolution: 5),
        throwsArgumentError,
      );
      expect(
        () => ContourSeries(expression: 'x', resolution: 1000),
        throwsArgumentError,
      );
    });

    test('resolution participates in equality', () {
      expect(
        ImplicitSeries(expression: 'x', resolution: 40),
        isNot(equals(ImplicitSeries(expression: 'x', resolution: 48))),
      );
      expect(
        ContourSeries(expression: 'x', resolution: 40),
        isNot(equals(ContourSeries(expression: 'x', resolution: 48))),
      );
    });
  });
}
