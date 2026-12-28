// Guard tests for the right-axis regression mapping and fit hardening
// plus the fitted-polyline snap override.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/regression_series_renderer.dart';
import 'package:plotter/src/sampling/regression_fit.dart';

/// Captures the geometry the renderer emits so the axis mapping can be
/// asserted without depending on pixel colors.
class _GeometrySpyCanvas implements Canvas {
  _GeometrySpyCanvas(PictureRecorder recorder) : _canvas = Canvas(recorder);

  final Canvas _canvas;
  final List<Path> paths = <Path>[];
  final List<Offset> circles = <Offset>[];

  @override
  void drawPath(Path path, Paint paint) {
    paths.add(path);
    _canvas.drawPath(path, paint);
  }

  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    circles.add(c);
    _canvas.drawCircle(c, radius, paint);
  }

  // The renderer only calls drawPath/drawCircle. Route everything else
  // to a no-op so `implements Canvas` stays lightweight (Canvas itself
  // only has factory constructors and cannot be extended).
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

double _poly(double x) =>
    math.pow(x, 12).toDouble() - 2 * math.pow(x, 7).toDouble() + 3 * x - 1;

void main() {
  group('regression right axis and fit', () {
    test('residuals and dots align with the fitted line on the right axis', () {
      const size = Size(300, 200);
      const viewport = PanZoom();
      final series = RegressionSeries(
        data: const [Offset(0, 100), Offset(5, 500), Offset(10, 900)],
        model: RegressionModel.linear,
        showResiduals: true,
        yAxis: YAxisSide.right,
      );
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: 0, xMax: 10, yMin: 0, yMax: 10),
        rightYAxis: const SecondaryAxisSpec(yMin: 0, yMax: 1000),
      );
      final ctx = PlotRenderContext(config, viewport, size);
      final fit = fitRegression(series);
      final sampled = SampledRegressionSeries(series, fit.fitted, fit.samples);

      final recorder = PictureRecorder();
      final canvas = _GeometrySpyCanvas(recorder);
      RegressionSeriesRenderer().render(
        canvas,
        ctx,
        sampled,
        const Color(0xFF00FF00),
      );

      // Residual path first, fitted polyline last.
      expect(canvas.paths, hasLength(2));
      final residualBounds = canvas.paths.first.getBounds();
      final fittedBounds = canvas.paths.last.getBounds();

      // Right-axis frame: y=900 -> 20 px, y=100 -> 180 px on a 200 px
      // plot. The left axis ([0,10]) maps those same values far off-canvas.
      final top = ctx.mapYForAxis(900, YAxisSide.right);
      final bottom = ctx.mapYForAxis(100, YAxisSide.right);
      expect(top, closeTo(20, 1e-6));
      expect(ctx.mapY(900), lessThan(0));
      expect(residualBounds.top, closeTo(top, 1e-6));
      expect(residualBounds.bottom, closeTo(bottom, 1e-6));
      expect(fittedBounds.top, closeTo(top, 1e-6));
      expect(fittedBounds.bottom, closeTo(bottom, 1e-6));

      expect(canvas.circles, hasLength(3));
      expect(canvas.circles[0].dy, closeTo(bottom, 1e-6));
      expect(
        canvas.circles[1].dy,
        closeTo(ctx.mapYForAxis(500, YAxisSide.right), 1e-6),
      );
      expect(canvas.circles[2].dy, closeTo(top, 1e-6));
    });

    test('snapTo snaps on the right-axis fitted polyline', () {
      const size = Size(300, 200);
      const viewport = PanZoom();
      final series = RegressionSeries(
        data: const [Offset(0, 100), Offset(5, 500), Offset(10, 900)],
        model: RegressionModel.linear,
        yAxis: YAxisSide.right,
      );
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: 0, xMax: 10, yMin: 0, yMax: 10),
        rightYAxis: const SecondaryAxisSpec(yMin: 0, yMax: 1000),
      );
      final ctx = PlotRenderContext(config, viewport, size);
      final fit = fitRegression(series);
      final sampled = SampledRegressionSeries(series, fit.fitted, fit.samples);

      final snap = RegressionSeriesRenderer().snapTo(
        const Offset(150, 100),
        ctx,
        sampled,
      );
      expect(snap, isNotNull);
      expect(snap!.series, same(series));
      expect(snap.y, closeTo(500, 5));
    });

    test('degree-12 fit returns finite, non-flat coefficients', () {
      final xs = [for (var i = 0; i <= 100; i++) i / 100];
      final data = [for (final x in xs) Offset(x, _poly(x))];
      final fit = fitRegression(
        RegressionSeries(
          data: data,
          model: RegressionModel.polynomial,
          degree: 12,
        ),
      );

      expect(fit.fitted, hasLength(120));
      for (final p in fit.fitted) {
        expect(p.dy.isFinite, isTrue);
        expect(p.dy, closeTo(_poly(p.dx), 1e-4));
      }
      expect((fit.fitted.last.dy - fit.fitted.first.dy).abs(), greaterThan(1));
      for (final s in fit.samples) {
        expect(s.predicted.isFinite, isTrue);
      }
    });

    test('all-invalid exponential data emits no spurious line', () {
      final series = RegressionSeries(
        data: const [Offset(0, -1), Offset(1, -2), Offset(2, -5)],
        model: RegressionModel.exponential,
        showResiduals: true,
      );
      final fit = fitRegression(series);
      expect(fit.fitted, isEmpty);
      expect(fit.samples, isEmpty);

      const size = Size(300, 200);
      const viewport = PanZoom();
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: 0, xMax: 10, yMin: 0, yMax: 10),
      );
      final ctx = PlotRenderContext(config, viewport, size);
      final sampled = SampledRegressionSeries(series, fit.fitted, fit.samples);
      final canvas = _GeometrySpyCanvas(PictureRecorder());
      RegressionSeriesRenderer().render(
        canvas,
        ctx,
        sampled,
        const Color(0xFF00FF00),
      );
      expect(canvas.paths.where((p) => !p.getBounds().isEmpty), isEmpty);
      expect(canvas.circles, isEmpty);
    });
  });
}
