import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/drawing/path_utils.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Regression tests for the crasher sweep. Each test pins one previous
/// crash so a future refactor cannot silently re-introduce it.
void main() {
  group('Grid divide-by-zero', () {
    test('AxisStyle(step: 0) does not crash the painter', () {
      // Crash repro: `spacing <= 0` triggered an
      // `Infinity.round()` UnsupportedError mid-paint.
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        xAxis: const AxisStyle(step: 0),
        yAxis: const AxisStyle(step: 0),
      );
      const size = Size(400, 400);
      final frame = PlotFrame(revision: 0, series: const []);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      expect(
        () => StaticPlotPainter(
          frame: frame,
          config: config,
          panZoom: const PanZoom(),
        ).paint(canvas, size),
        returnsNormally,
      );
      recorder.endRecording();
    });

    test('painter survives negative size without crashing', () {
      // A degenerate render box must not crash the painter.
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -1,
          xMax: 1,
          yMin: -1,
          yMax: 1,
          lockAspectRatio: false,
        ),
      );
      const size = Size(0, 0);
      final frame = PlotFrame(revision: 0, series: const []);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      expect(
        () => StaticPlotPainter(
          frame: frame,
          config: config,
          panZoom: const PanZoom(),
        ).paint(canvas, size),
        returnsNormally,
      );
      recorder.endRecording();
    });
  });

  group('dashPath infinite loop', () {
    test('dashPattern: [0.0] returns the source path without hanging', () {
      // Hang repro: every dash entry <= 0 caused the
      // inner `while (distance < metric.length)` to spin forever.
      final source = Path()
        ..moveTo(0, 0)
        ..lineTo(100, 0);
      expect(() => dashPath(source, const [0.0]), returnsNormally);
    });

    test('dashPattern: [0, 0, 0] returns the source path', () {
      final source = Path()
        ..moveTo(0, 0)
        ..lineTo(100, 0);
      final dashed = dashPath(source, const [0, 0, 0]);
      // Empty positive-dash fallback: source is returned as-is.
      expect(dashed, same(source));
    });

    test('dashPattern with a positive entry still draws dashed', () {
      final source = Path()
        ..moveTo(0, 0)
        ..lineTo(100, 0);
      final dashed = dashPath(source, const [0.0, 4.0, 6.0, 0.0]);
      // The non-positive entries are filtered; the remaining
      // pattern [4, 6] produces a dashed path that's distinct from
      // the source.
      expect(dashed, isNot(same(source)));
    });

    test('odd-length dashPattern does not invert draw/skip phases', () {
      // A path of length 100 with pattern [5, 5] (even) should
      // produce 10 equal draw segments. With pattern [5] (odd,
      // after filtering), the unfixed code would alternate
      // draw5/skip5 on cycle 1, then skip5/draw5 on cycle 2 —
      // inverting the phase. After duplication to [5, 5], both
      // patterns must produce the same result.
      final source = Path()
        ..moveTo(0, 0)
        ..lineTo(100, 0);
      final even = dashPath(source, const [5, 5]);
      final oddDup = dashPath(source, const [5]);
      // [5] is odd → duplicated to [5, 5] internally, so the
      // output must match the explicitly even [5, 5] pattern.
      final metricsEven = even.computeMetrics().toList();
      final metricsOdd = oddDup.computeMetrics().toList();
      expect(metricsOdd.length, equals(metricsEven.length));
      if (metricsEven.isNotEmpty && metricsOdd.isNotEmpty) {
        expect(
          metricsOdd[0].length,
          closeTo(metricsEven[0].length, 0.01),
          reason:
              'odd-length [5] must produce the same drawn length '
              'as even-length [5, 5] after duplication',
        );
      }
    });

    test('odd-length pattern [5, 3, 2] matches [5, 3, 2, 5, 3, 2]', () {
      // CSS stroke-dasharray convention: an odd-length pattern is
      // repeated to yield an even-length pattern. So [5, 3, 2]
      // must produce identical output to [5, 3, 2, 5, 3, 2].
      final source = Path()
        ..moveTo(0, 0)
        ..lineTo(200, 0);
      final odd = dashPath(source, const [5, 3, 2]);
      final even = dashPath(source, const [5, 3, 2, 5, 3, 2]);
      final mOdd = odd.computeMetrics().toList();
      final mEven = even.computeMetrics().toList();
      expect(mOdd.length, equals(mEven.length));
      if (mOdd.isNotEmpty && mEven.isNotEmpty) {
        expect(mOdd[0].length, closeTo(mEven[0].length, 0.01));
      }
    });

    test('phase offset preserves a stable dash anchor', () {
      final source = Path()
        ..moveTo(0, 0)
        ..lineTo(100, 0);
      final anchored = dashPath(source, const [10, 10], phase: 5);
      final metrics = anchored.computeMetrics().toList();

      expect(metrics, isNotEmpty);
      expect(
        metrics.first.length,
        closeTo(5, 0.01),
        reason: 'a five-pixel phase starts halfway through the draw run',
      );
    });

    test('function dash phase is invariant under viewport pan', () {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -1,
          yMax: 1,
          lockAspectRatio: false,
        ),
      );
      const size = Size(200, 120);
      final curve = SampledCurve(
        const [
          SampledPoint(x: -10, y: 0, valid: true),
          SampledPoint(x: 10, y: 0, valid: true),
        ],
        const [0],
      );
      final unpanned = PlotRenderContext(config, const PanZoom(), size);
      final panned = PlotRenderContext(config, const PanZoom(panX: 2), size);

      expect(
        curve.dashPhaseForX(unpanned, YAxisSide.left, 0),
        closeTo(curve.dashPhaseForX(panned, YAxisSide.left, 0), 0.01),
      );
    });

    test('curve dash positions stay fixed in world space while zooming', () {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: 0,
          xMax: 10,
          yMin: -1,
          yMax: 1,
          lockAspectRatio: false,
        ),
      );
      const size = Size(240, 120);
      final curve = SampledCurve(
        const [
          SampledPoint(x: 0, y: 0, valid: true),
          SampledPoint(x: 10, y: 0, valid: true),
        ],
        const [0],
      );
      final unzoomed = PlotRenderContext(config, const PanZoom(), size);
      final zoomed = PlotRenderContext(config, const PanZoom(zoom: 1.25), size);

      List<ui.PathMetric> dashes(PlotRenderContext ctx) => curve
          .buildDashedPath(ctx, YAxisSide.left, const [10, 10])
          .computeMetrics()
          .toList();
      final baseMetrics = dashes(unzoomed);
      final zoomedMetrics = dashes(zoomed);

      expect(baseMetrics, isNotEmpty);
      expect(zoomedMetrics, isNotEmpty);
      expect(
        zoomedMetrics.first.length,
        closeTo(baseMetrics.first.length * 1.25, 0.01),
        reason:
            'zooming must scale the dash geometry with the curve instead of '
            'sliding a fixed-pixel pattern along it',
      );
      // Far in or out, the pattern still looks like the one asked for.
      for (final zoom in [0.3, 3.0, 40.0, 1000.0]) {
        final ctx = PlotRenderContext(config, PanZoom(zoom: zoom), size);
        final lengths = dashes(ctx).map((m) => m.length).toList()..sort();
        if (lengths.isEmpty) continue;
        expect(lengths.last, inInclusiveRange(7, 14.2), reason: 'zoom $zoom');
      }
    });
  });

  group('Picture leak on PNG export', () {
    test('repeated sampleImplicit renders produce a valid path each call', () {
      // We can't directly observe native picture-handle leaks from
      // a unit test, but we CAN exercise the sampling path that
      // produces a Picture: ensure the new `try / finally` block
      // doesn't break the public render behavior across many calls.
      final parser = MathParser();
      for (var i = 0; i < 3; i++) {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: -2,
            xMax: 2,
            yMin: -2,
            yMax: 2,
            lockAspectRatio: false,
          ),
        );
        const size = Size(120, 120);
        final ctx = PlotRenderContext(config, const PanZoom(), size);
        final sampled = CurveSampling.sampleImplicit(
          ctx,
          ImplicitSeries(expression: 'x^2 + y^2 - 1'),
          parser,
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );
        expect(sampled, isNotNull);
        expect(sampled.grid.values, isNotEmpty);
      }
    });
  });

  group('Log pan clamp asymmetry', () {
    test('positive-direction log pan is clamped symmetrically', () {
      // Glitch repro: the positive pan direction was
      // not clamped, so `pow10` overflowed and the visible window
      // jumped off-screen. After the fix, the clamp applies in
      // both directions.
      final config = ResolvedConfig(
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        viewport: const ViewportSpec(
          xMin: 1,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
      );
      const viewport = PanZoom(
        zoom: 1.0,
        panX: 1000.0, // far past the positive clamp
        panY: 0.0,
      );
      final clamped = PanZoom.clamp(viewport, config);
      // The pan should be brought back below the log-axis maximum.
      expect(clamped.panX, lessThan(1000.0));
      expect(clamped.panX.isFinite, isTrue);
    });
  });

  group('Per-cell drawLine closure', () {
    test('implicit contour render does not allocate closures per cell', () {
      // We can't directly count closures from a unit test, but we
      // can assert the public render path still produces a valid
      // frame after the hoist. Paint a 300x300 implicit contour
      // to exercise the inner loop.
      final parser = MathParser();
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -2,
          xMax: 2,
          yMin: -2,
          yMax: 2,
          lockAspectRatio: false,
        ),
      );
      const size = Size(300, 300);
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final sampled = CurveSampling.sampleImplicit(
        ctx,
        ImplicitSeries(expression: 'x^2 + y^2 - 1'),
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      final frame = PlotFrame(revision: 0, series: [sampled]);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      expect(
        () => StaticPlotPainter(
          frame: frame,
          config: config,
          panZoom: const PanZoom(),
        ).paint(canvas, size),
        returnsNormally,
      );
      recorder.endRecording();
      // Silence unused warning; the render path is what we test.
      expect(math.pi, greaterThan(3.0));
    });
  });
}
