import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

import '../support/fit.dart';

/// Logarithmic-axis sampling: geometric walks, representability breaks
/// (no sentinel-edge streaks), and log-aware auto-fit.
PlotRenderContext _logCtx({
  double xMin = 1,
  double xMax = 1000,
  double yMin = -5,
  double yMax = 5,
  bool logX = true,
  bool logY = false,
}) {
  final viewport = vp.ViewportSpec(
    xMin: xMin,
    xMax: xMax,
    yMin: yMin,
    yMax: yMax,
    lockAspectRatio: false,
  );
  final config = ResolvedConfig(
    viewport: viewport,
    scale: ScaleSpec(
      xScale: logX ? ScaleType.logarithmic : ScaleType.linear,
      yScale: logY ? ScaleType.logarithmic : ScaleType.linear,
    ),
  );
  return PlotRenderContext(config, const PanZoom(), const Size(400, 400));
}

void main() {
  group('logarithmic sampling', () {
    test('function on log-x walks geometrically with no gaps', () {
      final parser = MathParser();
      final ctx = _logCtx();
      final curve = CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: '1 / x'),
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      expect(curve.points, isNotEmpty);
      // Every sample is representable: 1/x > 0 over x > 0.
      expect(curve.points.every((p) => p.valid), isTrue);
      // Geometric walk: adjacent ratio bounded. A linear walk over
      // 1..1000 starts with ratio ~2.25 (1 → 2.25).
      var maxRatio = 0.0;
      for (var i = 0; i + 1 < curve.points.length; i++) {
        final a = curve.points[i].x;
        final b = curve.points[i + 1].x;
        if (a > 0 && b > 0) maxRatio = math.max(maxRatio, b / a);
      }
      expect(maxRatio, lessThan(1.5));
    });

    test('function samples stay positive on log-x with xMin <= 0', () {
      final parser = MathParser();
      final ctx = _logCtx(xMin: -10, xMax: 100);
      final curve = CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: 'x'),
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      expect(curve.points, isNotEmpty);
      expect(curve.points.every((p) => p.x > 0), isTrue);
    });

    test('non-positive y breaks on log-y instead of streaking', () {
      final parser = MathParser();
      final ctx = _logCtx(
        logX: false,
        logY: true,
        xMin: -5,
        xMax: 5,
        yMin: -10,
        yMax: 10,
      );
      // y = x² - 1 over x in [-5, 5]: positive outside (-1, 1),
      // negative (unrepresentable) inside — the middle must break.
      final curve = CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: 'x^2 - 1'),
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      // Function output drops invalid samples and records segment
      // breaks: every emitted point is representable, and the gap
      // splits the curve into segments.
      expect(curve.points, isNotEmpty);
      expect(curve.points.every((p) => p.valid), isTrue);
      expect(curve.points.every((p) => p.y > 0), isTrue);
      expect(
        curve.segmentStarts.length,
        greaterThan(1),
        reason: 'the unrepresentable middle must split segments',
      );
    });

    test('parametric outputs break on log axes', () {
      final parser = MathParser();
      final ctx = _logCtx();
      final curve = CurveSampling.sampleParametric(
        ctx,
        ParametricSeries(xExpression: 'cos(t)', yExpression: 'sin(t)'),
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      // Unit circle: half the points have x < 0 or y < 0... y range
      // here is linear [-5, 5], so only x <= 0 breaks (log-x only).
      final invalid = curve.points.where((p) => !p.valid).length;
      expect(invalid, greaterThan(0));
      for (final p in curve.points) {
        if (p.valid) expect(p.x, greaterThan(0.0));
      }
    });

    test('polar outputs break on log axes', () {
      final parser = MathParser();
      final ctx = _logCtx();
      final curve = CurveSampling.samplePolar(
        ctx,
        PolarSeries(rExpression: '5'),
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      final invalid = curve.points.where((p) => !p.valid).length;
      expect(invalid, greaterThan(0));
      for (final p in curve.points) {
        if (p.valid) expect(p.x, greaterThan(0.0));
      }
    });

    test('implicit grid spreads its columns over the decades', () {
      final parser = MathParser();
      final ctx = _logCtx(xMin: -5, xMax: 5);
      final sampled = CurveSampling.sampleImplicit(
        ctx,
        ImplicitSeries(expression: 'x^2 + y^2 = 9'),
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      // A viewport from -5 shows three decades below its upper bound. Every
      // column sits at a positive x, and each decade gets the same number.
      final xs = [
        for (var i = 0; i < sampled.grid.columns; i++)
          sampled.grid.x.at(i / (sampled.grid.columns - 1)),
      ];
      expect(xs.first, greaterThan(0));
      final ratio = xs[1] / xs[0];
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i] / xs[i - 1], closeTo(ratio, 1e-9));
      }
      expect(sampled.grid.values.any((v) => v.isNaN), isFalse);
    });

    test('vector field skips non-positive cells on log axes', () async {
      final sampler = SyncExpressionSampler();
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(
            series: [VectorFieldSeries(dxExpression: '1', dyExpression: '0')],
          ),
          config: ResolvedConfig(
            viewport: const vp.ViewportSpec(
              xMin: -5,
              xMax: 5,
              yMin: -5,
              yMax: 5,
              lockAspectRatio: false,
            ),
            scale: const ScaleSpec(xScale: ScaleType.logarithmic),
          ),
          panZoom: const PanZoom(),
          size: const Size(400, 400),
          revision: 0,
        ),
      );
      final field = frame.series.first as SampledVectorFieldSeries;
      expect(field.samples, isNotEmpty);
      expect(field.samples.every((s) => s.x > 0), isTrue);
    });

    test('slope trajectories mark log-crossings invalid', () async {
      final sampler = SyncExpressionSampler();
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(
            series: [
              SlopeFieldSeries(
                expression: '1',
                resolution: 6,
                initialConditions: const [Offset(1, 1)],
              ),
            ],
          ),
          config: ResolvedConfig(
            viewport: const vp.ViewportSpec(
              xMin: -5,
              xMax: 5,
              yMin: -5,
              yMax: 5,
              lockAspectRatio: false,
            ),
            scale: const ScaleSpec(xScale: ScaleType.logarithmic),
          ),
          panZoom: const PanZoom(),
          size: const Size(400, 400),
          revision: 0,
        ),
      );
      final slope = frame.series.first as SampledSlopeFieldSeries;
      expect(slope.trajectories, isNotEmpty);
      for (final traj in slope.trajectories) {
        for (final p in traj.points) {
          if (p.valid) expect(p.x, greaterThan(0.0));
        }
      }
    });

    test('heatmap starts at the clamped lower bound on log-x', () async {
      final sampler = SyncExpressionSampler();
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(
            series: [HeatmapSeries(expression: 'x + y', resolution: 10)],
          ),
          config: ResolvedConfig(
            viewport: const vp.ViewportSpec(
              xMin: -5,
              xMax: 5,
              yMin: -5,
              yMax: 5,
              lockAspectRatio: false,
            ),
            scale: const ScaleSpec(xScale: ScaleType.logarithmic),
          ),
          panZoom: const PanZoom(),
          size: const Size(400, 400),
          revision: 0,
        ),
      );
      final heat = frame.series.first as SampledHeatmapSeries;
      // A non-positive bound is clamped before the visible range reaches
      // samplers. The heatmap must therefore start at the positive edge,
      // rather than evaluating invisible negative cells and leaving an
      // artificial NaN band at the canvas edge.
      expect(heat.grid.values.every((z) => z.isFinite), isTrue);
    });

    test('negative discrete points do not park at the edge on log-x', () async {
      // A point at x = -5 is unrepresentable on log-x: it must be
      // skipped, not drawn at the pad edge.
      const size = Size(400, 400);
      final config = ResolvedConfig(
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      StaticPlotPainter(
        frame: PlotFrame(
          revision: 0,
          series: [
            SampledPointSeries(
              PointSeries(position: PlotPoint('-5', '1')),
              -5,
              1,
            ),
          ],
        ),
        config: config,
        panZoom: const PanZoom(),
        ctx: ctx,
      ).paint(canvas, size);
      final picture = recorder.endRecording();
      final image = await picture.toImage(400, 400);
      addTearDown(image.dispose);
      final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      var dark = 0;
      for (var i = 0; i < bytes.length; i += 4) {
        if (bytes[i] < 128) dark++;
      }
      expect(dark, 0, reason: 'unrepresentable point must not draw');
    });

    test('autoFit samples geometrically on log axes', () {
      final viewport = vp.ViewportSpec(
        xMin: 1,
        xMax: 1000,
        yMin: -2,
        yMax: 2,
        lockAspectRatio: false,
      );
      final fit = fitSeries(
        [FunctionSeries(expression: '1 / x')],
        window: viewport,
        parameters: PlotParameters.empty,
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
      );
      expect(fit, isNotNull);
      expect(fit!.yMax.isFinite, isTrue);
      expect(fit.yMin.isFinite, isTrue);
      // 1/x over [1, 1000] spans a decade-rich range; the fit must
      // reflect small-x values (y up to 1), not just the top decade.
      expect(fit.yMax, greaterThan(0.5));
    });
  });
}
