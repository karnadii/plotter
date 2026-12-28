import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/contour_series_renderer.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Guard: [ContourSeriesRenderer.snapTo] works end-to-end against a
/// real sampled grid (no grid mocks). `x^2 + y^2` has circular isolines of
/// radius `sqrt(z)`, so snap targets are known exactly.
///
/// Behavior pinned here (read from the implementation): the renderer walks
/// every segment of every target level and keeps the nearest projection,
/// returning null only when no segment exists at all (`minSqDist` stays
/// infinite). A cursor far from every isoline still returns a result —
/// with a large [SnapResult.pixelDistance]; the 20-px snap-radius filter
/// lives in `PlotPainterUtils.findSnapResult`, not in the renderer.
PlotRenderContext _ctx(Size size) {
  const viewport = vp.ViewportSpec(
    xMin: -5,
    xMax: 5,
    yMin: -5,
    yMax: 5,
    lockAspectRatio: false,
  );
  final config = ResolvedConfig().copyWith(viewport: viewport);
  return PlotRenderContext(config, const PanZoom(), size);
}

SampledContourSeries _sample(PlotRenderContext ctx, ContourSeries series) {
  return CurveSampling.sampleContour(
    ctx,
    series,
    MathParser(),
    PlotParameters.empty,
    holder: CurveCacheHolder(),
  );
}

void main() {
  // Viewport -5..5 on a 400x400 canvas: 40 px per world unit, origin at
  // the canvas centre (200, 200). Radius-1 isoline passes through
  // world (1, 0) = canvas (240, 200); radius-2 through (2, 0) = (280, 200).
  const size = Size(400, 400);

  group('contour snap-to-curve', () {
    test('snaps near a known isoline point', () {
      final ctx = _ctx(size);
      final sampled = _sample(
        ctx,
        ContourSeries(expression: 'x*x + y*y', levels: const [1, 4]),
      );
      // 4 px right of the radius-1 circle at (1, 0): well within one
      // grid cell (grid is 140x140 over 10 world units ≈ 0.07 units).
      final result = ContourSeriesRenderer().snapTo(
        const Offset(244, 200),
        ctx,
        sampled,
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(1.0, 0.1));
      expect(result.y, closeTo(0.0, 0.1));
      expect(result.x * result.x + result.y * result.y, closeTo(1.0, 0.15));
      expect(result.pixelDistance, lessThan(20.0));
    });

    test('far cursor still returns a result with large distance; '
        'null only when no isoline exists', () {
      final ctx = _ctx(size);
      final sampled = _sample(
        ctx,
        ContourSeries(expression: 'x*x + y*y', levels: const [1, 4]),
      );
      final near = ContourSeriesRenderer().snapTo(
        const Offset(244, 200),
        ctx,
        sampled,
      );
      // Canvas corner: far from both circles, but segments exist, so
      // the renderer reports the nearest contour point regardless of
      // distance (the snap-radius filter lives in the caller).
      final far = ContourSeriesRenderer().snapTo(
        const Offset(0, 0),
        ctx,
        sampled,
      );
      expect(near, isNotNull);
      expect(far, isNotNull);
      expect(
        far!.pixelDistance,
        greaterThan(near!.pixelDistance),
        reason: 'a cursor further from the contour reports a larger distance',
      );
      expect(far.pixelDistance, greaterThan(20.0));

      // Level 10000 never crosses the sampled range (max x^2+y^2 = 50
      // on this viewport): no segments, so minSqDist stays infinite.
      final empty = _sample(
        ctx,
        ContourSeries(expression: 'x*x + y*y', levels: const [10000]),
      );
      final none = ContourSeriesRenderer().snapTo(
        const Offset(200, 200),
        ctx,
        empty,
      );
      expect(none, isNull);
    });

    test('nearest level wins with two close levels', () {
      final ctx = _ctx(size);
      final sampled = _sample(
        ctx,
        ContourSeries(expression: 'x*x + y*y', levels: const [1, 4]),
      );
      final renderer = ContourSeriesRenderer();
      // Just outside the radius-1 circle: snaps to level 1, not level 4.
      final onInner = renderer.snapTo(const Offset(244, 200), ctx, sampled);
      // Just inside the radius-2 circle: snaps to level 4, not level 1.
      final onOuter = renderer.snapTo(const Offset(276, 200), ctx, sampled);
      expect(onInner, isNotNull);
      expect(onOuter, isNotNull);
      expect(
        onInner!.x * onInner.x + onInner.y * onInner.y,
        closeTo(1.0, 0.15),
      );
      expect(onOuter!.x * onOuter.x + onOuter.y * onOuter.y, closeTo(4.0, 0.3));
    });
  });
}
