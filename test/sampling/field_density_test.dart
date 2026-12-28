import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/drawing/field_grid.dart';

PlotRenderContext _makeCtx({
  ViewportSpec viewport = const ViewportSpec(
    xMin: -10,
    xMax: 10,
    yMin: -10,
    yMax: 10,
    lockAspectRatio: false,
  ),
  PanZoom panZoom = const PanZoom(),
  Size size = const Size(400, 400),
}) => PlotRenderContext(ResolvedConfig(viewport: viewport), panZoom, size);

void main() {
  group('Field spacing zoom regeneration', () {
    test('the field grid shrinks on zoom in, grows on zoom out, stays invariant on pan', () {
      final baseCtx = _makeCtx();
      final baseSpacing = FieldGrid.of(
        baseCtx,
        yAxis: YAxisSide.left,
        resolution: 20,
      );

      final zoom5Ctx = _makeCtx(panZoom: const PanZoom(zoom: 5.0));
      final zoom5Spacing = FieldGrid.of(
        zoom5Ctx,
        yAxis: YAxisSide.left,
        resolution: 20,
      );
      expect(zoom5Spacing.stepX, lessThan(baseSpacing.stepX));
      expect(zoom5Spacing.stepY, lessThan(baseSpacing.stepY));

      final zoom20Ctx = _makeCtx(panZoom: const PanZoom(zoom: 20.0));
      final zoom20Spacing = FieldGrid.of(
        zoom20Ctx,
        yAxis: YAxisSide.left,
        resolution: 20,
      );
      expect(zoom20Spacing.stepX, lessThan(zoom5Spacing.stepX));
      expect(zoom20Spacing.stepY, lessThan(zoom5Spacing.stepY));

      final zoomOutCtx = _makeCtx(panZoom: const PanZoom(zoom: 0.1));
      final zoomOutSpacing = FieldGrid.of(
        zoomOutCtx,
        yAxis: YAxisSide.left,
        resolution: 20,
      );
      expect(zoomOutSpacing.stepX, greaterThan(baseSpacing.stepX));
      expect(zoomOutSpacing.stepY, greaterThan(baseSpacing.stepY));

      final panCtx = _makeCtx(panZoom: const PanZoom(panX: 37.5, panY: -19.25));
      final panSpacing = FieldGrid.of(
        panCtx,
        yAxis: YAxisSide.left,
        resolution: 20,
      );
      expect(panSpacing.stepX, equals(baseSpacing.stepX));
      expect(panSpacing.stepY, equals(baseSpacing.stepY));
    });

    test('the field grid scales target count by aspect ratio and handles Size.zero', () {
      final wideCtx = _makeCtx(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        size: const Size(800, 200),
      );
      final wideSpacing = FieldGrid.of(
        wideCtx,
        yAxis: YAxisSide.left,
        resolution: 20,
      );
      expect(wideSpacing.stepY, greaterThan(wideSpacing.stepX));

      final zeroCtx = _makeCtx(size: Size.zero);
      final zeroSpacing = FieldGrid.of(
        zeroCtx,
        yAxis: YAxisSide.left,
        resolution: 20,
      );
      expect(zeroSpacing.stepX.isFinite && zeroSpacing.stepX > 0, isTrue);
      expect(zeroSpacing.stepY.isFinite && zeroSpacing.stepY > 0, isTrue);
    });

    test('VectorFieldSeries and SlopeFieldSeries regenerate finer arrows when zoomed in and stay bounded when zoomed out', () async {
      final sampler = SyncExpressionSampler();
      const viewport = ViewportSpec(
        xMin: -10,
        xMax: 10,
        yMin: -10,
        yMax: 10,
        lockAspectRatio: false,
      );
      final vectorSeries = VectorFieldSeries(
        dxExpression: 'y',
        dyExpression: '-sin(x)',
        resolution: 16,
      );
      final slopeSeries = SlopeFieldSeries(
        expression: 'y * (1 - y / 10)',
        resolution: 16,
      );

      Future<PlotFrame> sampleAt(double zoom) => sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [vectorSeries, slopeSeries]),
          config: ResolvedConfig(viewport: viewport),
          panZoom: PanZoom(zoom: zoom),
          size: const Size(400, 400),
          revision: 0,
        ),
      );

      final baseFrame = await sampleAt(1.0);
      final zoomInFrame = await sampleAt(5.0);
      final zoomOutFrame = await sampleAt(0.1);

      final baseVector = baseFrame.series[0] as SampledVectorFieldSeries;
      final zoomInVector = zoomInFrame.series[0] as SampledVectorFieldSeries;
      final zoomOutVector = zoomOutFrame.series[0] as SampledVectorFieldSeries;

      final baseSlope = baseFrame.series[1] as SampledSlopeFieldSeries;
      final zoomInSlope = zoomInFrame.series[1] as SampledSlopeFieldSeries;
      final zoomOutSlope = zoomOutFrame.series[1] as SampledSlopeFieldSeries;

      // At zoom=5, cell spacing in world units must be strictly finer than base.
      double minStepX(Iterable<double> xs) {
        final sorted = xs.toSet().toList()..sort();
        var best = double.infinity;
        for (var i = 1; i < sorted.length; i++) {
          final d = sorted[i] - sorted[i - 1];
          if (d > 1e-12 && d < best) best = d;
        }
        return best;
      }

      expect(
        minStepX(zoomInVector.samples.map((s) => s.x)),
        lessThan(minStepX(baseVector.samples.map((s) => s.x))),
      );
      expect(
        minStepX(zoomInSlope.field.map((s) => s.x)),
        lessThan(minStepX(baseSlope.field.map((s) => s.x))),
      );

      // Density shouldn't explode to 16x when zoomed out or vanish when zoomed in.
      expect(zoomInVector.samples.length, greaterThanOrEqualTo(64));
      expect(zoomOutVector.samples.length, lessThanOrEqualTo(900));
      expect(zoomInSlope.field.length, greaterThanOrEqualTo(64));
      expect(zoomOutSlope.field.length, lessThanOrEqualTo(900));
    });
  });

  group('ODE slope-field trajectory persistence', () {
    test('logistic field preserves off-screen seed trajectories across zoom and pan', () async {
      final sampler = SyncExpressionSampler();
      final series = SlopeFieldSeries(
        expression: 'y * (1 - y / 10)',
        resolution: 15,
        initialConditions: const [
          Offset(0, 1),
          Offset(0, 5),
          Offset(0, 14),
          Offset(0, 20),
        ],
      );

      Future<SampledSlopeFieldSeries> sampleWindow({
        required ViewportSpec viewport,
        PanZoom panZoom = const PanZoom(),
      }) async {
        final frame = await sampler.sample(
          PlotSampleRequest(
            spec: PlotSpec(series: [series]),
            config: ResolvedConfig(viewport: viewport),
            panZoom: panZoom,
            size: const Size(600, 400),
            revision: 0,
          ),
        );
        return frame.series.first as SampledSlopeFieldSeries;
      }

      // Exact example viewport [0, 10] x [0, 15]: (0, 20) starts above yMax=15
      // and must still enter the viewport and converge toward y=10.
      final initial = await sampleWindow(
        viewport: const ViewportSpec(
          xMin: 0,
          xMax: 10,
          yMin: 0,
          yMax: 15,
          lockAspectRatio: false,
        ),
      );
      expect(initial.trajectories, hasLength(4));
      for (final traj in initial.trajectories) {
        final inView = traj.points
            .where(
              (p) => p.valid && p.x >= 0 && p.x <= 10 && p.y >= 0 && p.y <= 15,
            )
            .toList();
        expect(inView, isNotEmpty);
        expect(inView.last.y, closeTo(10.0, 0.25));
      }

      // Zoomed/panned window [-4, 12] x [2, 11.8] (like the 1.5x screenshot):
      // both (0, 14) and (0, 20) start above yMax + dy and must stay visible.
      final zoomed = await sampleWindow(
        viewport: const ViewportSpec(
          xMin: -4,
          xMax: 12,
          yMin: 2,
          yMax: 11.8,
          lockAspectRatio: false,
        ),
      );
      expect(zoomed.trajectories, hasLength(4));
      for (final traj in zoomed.trajectories) {
        final inView = traj.points
            .where(
              (p) =>
                  p.valid && p.x >= -4 && p.x <= 12 && p.y >= 2 && p.y <= 11.8,
            )
            .toList();
        expect(inView, isNotEmpty);
        expect(inView.last.y, closeTo(10.0, 0.25));
      }
    });

    test('far off-screen X seed approaches zoomed window without blowing step budget', () async {
      final sampler = SyncExpressionSampler();
      final series = SlopeFieldSeries(
        expression: 'y * (1 - y / 10)',
        resolution: 10,
        initialConditions: const [Offset(0, 5)],
      );
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: ResolvedConfig(
            viewport: const ViewportSpec(
              xMin: 5.0,
              xMax: 5.01,
              yMin: 9.5,
              yMax: 10.5,
              lockAspectRatio: false,
            ),
          ),
          panZoom: const PanZoom(),
          size: const Size(400, 400),
          revision: 0,
        ),
      );
      final sampled = frame.series.first as SampledSlopeFieldSeries;
      final pts = sampled.trajectories.single.points;
      expect(pts.last.x, closeTo(5.01, 1e-6));
      expect(pts.any((p) => p.x >= 5.0 && p.x <= 5.01), isTrue);
    });

    test('oscillating trajectory dipping outside yRange continues and re-enters viewport', () async {
      final sampler = SyncExpressionSampler();
      final series = SlopeFieldSeries(
        expression: 'cos(x)',
        resolution: 8,
        initialConditions: const [Offset(0, 0)],
      );
      const xMax = 4 * math.pi;
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: ResolvedConfig(
            viewport: const ViewportSpec(
              xMin: 0,
              xMax: xMax,
              yMin: -0.5,
              yMax: 0.5,
              lockAspectRatio: false,
            ),
          ),
          panZoom: const PanZoom(),
          size: const Size(400, 300),
          revision: 0,
        ),
      );
      final sampled = frame.series.first as SampledSlopeFieldSeries;
      final pts = sampled.trajectories.single.points;
      expect(pts.last.x, closeTo(xMax, 1e-6));
      expect(pts.last.y, closeTo(0.0, 1e-2));
    });

    test(
      'finite-time blow-up equation terminates cleanly with finite points',
      () async {
        final sampler = SyncExpressionSampler();
        final series = SlopeFieldSeries(
          expression: 'y * y',
          resolution: 6,
          initialConditions: const [Offset(0, 1)],
        );
        final frame = await sampler.sample(
          PlotSampleRequest(
            spec: PlotSpec(series: [series]),
            config: ResolvedConfig(
              viewport: const ViewportSpec(
                xMin: 0,
                xMax: 5,
                yMin: -5,
                yMax: 5,
                lockAspectRatio: false,
              ),
            ),
            panZoom: const PanZoom(),
            size: const Size(400, 300),
            revision: 0,
          ),
        );
        final sampled = frame.series.first as SampledSlopeFieldSeries;
        final pts = sampled.trajectories.single.points;
        expect(pts, isNotEmpty);
        for (final p in pts) {
          expect(p.x.isFinite, isTrue);
          expect(p.y.isFinite, isTrue);
        }
        // Analytical blow-up is at x = 1; must stop before xMax = 5.
        expect(pts.last.x, lessThan(2.0));
      },
    );

    test('sync and async BatchSampling slope lanes agree tick-for-tick on off-screen seed', () async {
      final ctx = _makeCtx(
        viewport: const ViewportSpec(
          xMin: 2,
          xMax: 8,
          yMin: 2,
          yMax: 12,
          lockAspectRatio: false,
        ),
      );
      final series = SlopeFieldSeries(
        expression: 'x + y',
        resolution: 6,
        initialConditions: const [Offset(0, 14)],
      );

      BatchEvaluationResult evalStub(
        String expr,
        List<double> xs,
        Map<String, double> params,
      ) {
        final y = params['y'] ?? 0.0;
        return BatchEvaluationSuccess([for (final x in xs) x + y]);
      }

      final sync = BatchSampling.sampleSlopeFieldSync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalGrid: evalStub,
      );
      final asyncRes = await BatchSampling.sampleSlopeFieldAsync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalGrid: (e, xs, p) async => evalStub(e, xs, p),
      );

      List<(double, double, bool)> key(SampledCurve c) => [
        for (final p in c.points) (p.x, p.y, p.valid),
      ];

      expect(asyncRes.series.field, equals(sync.series.field));
      expect(
        key(asyncRes.series.trajectories.single),
        orderedEquals(key(sync.series.trajectories.single)),
      );
    });
  });
}
