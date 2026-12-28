import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/series_renderers/contour_series_renderer.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

PlotFrame sampledFrame(
  List<PlotSeries> series, {
  ResolvedConfig? config,
  PanZoom panZoom = const PanZoom(),
  Size size = const Size(400, 300),
  ExpressionParser? parser,
  CurveCacheHolder? holder,
}) {
  final effectiveConfig = config ?? ResolvedConfig();
  final effectiveParser = parser ?? MathParser();
  final h = holder ?? CurveCacheHolder();
  final ctx = PlotRenderContext(effectiveConfig, panZoom, size);
  return PlotFrame(
    revision: 0,
    series: [
      for (final item in series)
        sampledSeries(item, ctx, effectiveParser, holder: h),
    ],
  );
}

SampledSeries sampledSeries(
  PlotSeries series,
  PlotRenderContext ctx,
  ExpressionParser parser, {
  CurveCacheHolder? holder,
}) {
  final h = holder ?? CurveCacheHolder();
  return switch (series) {
    FunctionSeries() => SampledCurveSeries(
      series,
      CurveSampling.sampleFunction(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: h,
      ),
    ),
    ParametricSeries() => SampledCurveSeries(
      series,
      CurveSampling.sampleParametric(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: h,
      ),
    ),
    PolarSeries(:final rExpressions) when rExpressions != null =>
      SampledCurveSeries(
        series,
        CurveSampling.samplePolar(
          ctx,
          series,
          parser,
          PlotParameters.empty,
          holder: h,
        ),
      ),
    _ => SampledRawSeries(series),
  };
}

void main() {
  group('PlotPainterUtils.findSnapResult', () {
    test('returns null when snap-to-curve is disabled', () {
      final config = ResolvedConfig(
        interaction: const PlotInteraction(enableSnapToCurve: false),
      );
      final result = PlotPainterUtils.findSnapResult(
        const Offset(10, 10),
        const Size(400, 300),
        sampledFrame([FunctionSeries(expression: 'x')]),
        config,
        const PanZoom(),
      );
      expect(result, isNull);
    });

    test('forceSnap=true finds snap even when disabled', () {
      final config = ResolvedConfig(
        interaction: const PlotInteraction(enableSnapToCurve: false),
      );
      // y = x passes through the origin, so the snap point near
      // the center of a 400x300 canvas should be ~ (200, 150).
      // (world: 0,0 → canvas: 200, 150 in the default viewport.)
      final result = PlotPainterUtils.findSnapResult(
        const Offset(200, 150),
        const Size(400, 300),
        sampledFrame([FunctionSeries(expression: 'x')]),
        config,
        const PanZoom(),
        forceSnap: true,
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(0.0, 1e-6));
    });

    test('curve snap takes priority over grid snap (coordinate readout)', () {
      // With both snap-to-curve and snap-to-grid enabled and the
      // cursor over a curve, the snap result must be on the curve
      // (y == x in this case), not the nearest grid intersection.
      const size = Size(400, 300);
      final config = ResolvedConfig(
        interaction: const PlotInteraction(
          enableSnapToCurve: true,
          enableSnapToGrid: true,
        ),
      );
      // Cursor near the centre of a 400x300 canvas. The default
      // viewport is xMin=-10..xMax=10, yMin=-10..yMax=10. y = x
      // passes through the origin (canvas 200, 150).
      const cursor = Offset(210, 150);
      final result = PlotPainterUtils.findSnapResult(
        cursor,
        size,
        sampledFrame([FunctionSeries(expression: 'x')]),
        config,
        const PanZoom(),
      );
      expect(result, isNotNull);
      // The snap point must be ON the curve y = x, so the world-space
      // x and y coordinates must be equal (within the canvas-pixel
      // tolerance of the curve). Grid snap would return the nearest
      // grid intersection, which is not generally on y = x.
      expect(
        result!.x,
        closeTo(result.y, 0.5),
        reason: 'snap point should be on the curve y = x',
      );
      // And the snap distance must be small (within the 20-px snap
      // radius, otherwise the result is null by spec).
      expect(result.pixelDistance, lessThan(20.0));
    });

    test('returns null outside the 20-px snap radius', () {
      // The curve snap distance is 20 px (PlotConstants.maxCurveSnapDistance,
      // enforced in PlotPainterUtils.findSnapResult). A cursor 50 px from
      // the curve should not snap.
      final config = ResolvedConfig(
        interaction: const PlotInteraction(enableSnapToCurve: true),
      );
      // y = x at the canvas centre is (200, 150). 50 px above is
      // (200, 100) — well outside the 20-px snap radius.
      final result = PlotPainterUtils.findSnapResult(
        const Offset(200, 100),
        const Size(400, 300),
        sampledFrame([FunctionSeries(expression: 'x')]),
        config,
        const PanZoom(),
      );
      expect(result, isNull);
    });

    test('ContourSeries snaps to the nearest isoline point', () {
      // x^2 + y^2 = 4 is the circle of radius 2 centered at the
      // origin. The default viewport is xMin=-10..xMax=10, so the
      // circle is at world-space radius 2 (canvas radius ~20px).
      // Cursor near the right edge of the circle should snap to
      // approximately (2, 0) in world coords.
      const size = Size(400, 300);
      final parser = MathParser();
      final config = ResolvedConfig(
        interaction: const PlotInteraction(enableSnapToCurve: true),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final series = ContourSeries(
        expression: 'x^2 + y^2',
        levels: const [4.0],
      );
      final sampled = CurveSampling.sampleContour(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      final result = ContourSeriesRenderer().snapTo(
        const Offset(220, 150),
        ctx,
        sampled,
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(2.0, 0.1));
      expect(result.y, closeTo(0.0, 0.1));
      expect(result.pixelDistance, lessThan(20.0));
    });

    test('ContourSeries returns a far snap point when cursor is far', () {
      // The 20-px radius filter lives in PlotPainterUtils.findSnapResult,
      // not in the renderer. The renderer reports the nearest contour
      // point regardless of distance; the wrapper decides whether to
      // surface it. Verify the renderer's distance grows with the cursor
      // displacement so the wrapper will reject it.
      const size = Size(400, 300);
      final parser = MathParser();
      final config = ResolvedConfig(
        interaction: const PlotInteraction(enableSnapToCurve: true),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final series = ContourSeries(
        expression: 'x^2 + y^2',
        levels: const [4.0],
      );
      final sampled = CurveSampling.sampleContour(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      final near = ContourSeriesRenderer().snapTo(
        const Offset(220, 150),
        ctx,
        sampled,
      );
      final far = ContourSeriesRenderer().snapTo(
        const Offset(350, 150),
        ctx,
        sampled,
      );
      expect(near, isNotNull);
      expect(far, isNotNull);
      expect(
        far!.pixelDistance,
        greaterThan(near!.pixelDistance),
        reason: 'A cursor further from the contour should report a larger pixelDistance',
      );
    });
  });
}
