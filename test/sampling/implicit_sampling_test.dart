import 'dart:ui' show PictureRecorder;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

void main() {
  group('Implicit & Inequality Series Tests', () {
    group('without one relation', () {
      Future<PlotFrame> sample(String text) => SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [ImplicitSeries(expression: text)]),
          config: ResolvedConfig(),
          panZoom: const PanZoom(),
          size: const Size(200, 200),
          revision: 1,
        ),
      );
      List<double> valuesOf(PlotFrame frame) =>
          (frame.series.single as SampledImplicitSeries).grid.values;

      test('a formula is drawn where it is zero', () async {
        // The comparison in the braces and the ! belong to the formula.
        for (final formula in ['x*y', 'y - {x < 0: 1; x}', 'x! - y']) {
          final frame = await sample(formula);
          expect(frame.diagnostic, isNull, reason: formula);
          expect(valuesOf(frame).any((v) => v.isFinite), isTrue);
        }
      });

      test('what no line can show is explained', () async {
        // It would otherwise show x = 0, the one place that it excludes.
        for (final relation in ['x != 0', 'x < 1 > y']) {
          final frame = await sample(relation);
          expect(
            frame.diagnostic?.message,
            startsWith('Cannot plot "$relation": only "="'),
          );
          expect(valuesOf(frame), everyElement(isNaN));
        }
      });
    });

    test('configurable fill style renders an inequality region', () {
      final viewport = const vp.ViewportSpec(
        xMin: -3,
        xMax: 3,
        yMin: -3,
        yMax: 3,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const size = Size(200, 200);
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final parser = MathParser();
      final series = ImplicitSeries(
        expression: 'y <= sin(x)',
        style: const SeriesStyle(
          color: Color(0xFF00FF00),
          fillColor: Color(0xFFFF0000),
          fillOpacity: 0.4,
        ),
      );
      final sampled = CurveSampling.sampleImplicit(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      PlotPainterUtils.rendererFor(series)!
          .render(canvas, ctx, sampled, const Color(0xFF00FF00));
      expect(recorder.endRecording(), isNotNull);
    });

    test('Splits and rewrites implicit equality x^2 + y^2 = 9', () {
      final parser = MathParser();
      final viewport = const vp.ViewportSpec(
        xMin: -5,
        xMax: 5,
        yMin: -5,
        yMax: 5,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const size = Size(400, 400);
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final series = ImplicitSeries(expression: 'x^2 + y^2 = 9');
      final sampled = CurveSampling.sampleImplicit(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );

      expect(sampled.operator, ImplicitOperator.equals);
      expect(sampled.rewrittenExpression, '(x^2 + y^2) - (9)');
      expect(
        sampled.grid.values.length,
        sampled.grid.columns * sampled.grid.rows,
      );

      // Center value (0, 0) should evaluate to (0^2 + 0^2) - 9 = -9
      final midX = sampled.grid.columns ~/ 2;
      final midY = sampled.grid.rows ~/ 2;
      final centerVal = sampled.grid.values[midY * sampled.grid.columns + midX];
      expect(centerVal, closeTo(-9.0, 0.01));
    });

    test('Splits and rewrites inequality y <= sin(x)', () {
      final parser = MathParser();
      final viewport = const vp.ViewportSpec(
        xMin: -5,
        xMax: 5,
        yMin: -5,
        yMax: 5,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const size = Size(400, 400);
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final series = ImplicitSeries(expression: 'y <= sin(x)');
      final sampled = CurveSampling.sampleImplicit(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );

      expect(sampled.operator, ImplicitOperator.lessEqual);
      expect(sampled.rewrittenExpression, '(y) - (sin(x))');
    });

    test('A6: == normalizes to a single = rewrite (renders the contour)', () {
      // `x == 0` is the same zero-contour as `x = 0`: normalize
      // before scanning so it rewrites instead of falling through
      // to the warning path with the raw string unevaluated.
      final parser = MathParser();
      final viewport = const vp.ViewportSpec(
        xMin: -5,
        xMax: 5,
        yMin: -5,
        yMax: 5,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const size = Size(400, 400);
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final series = ImplicitSeries(expression: 'x == 0');
      final sampled = CurveSampling.sampleImplicit(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );

      // Normalized to the `=` rewrite, so the contour renders.
      expect(sampled.operator, ImplicitOperator.equals);
      expect(sampled.rewrittenExpression, '(x) - (0)');
    });

    test(
      'split expressions use the supplied operator without parsing a relation',
      () {
        final parser = MathParser();
        final viewport = const vp.ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: false,
        );
        final config = ResolvedConfig().copyWith(viewport: viewport);
        const size = Size(400, 400);
        final ctx = PlotRenderContext(config, const PanZoom(), size);

        final series = ImplicitSeries(
          lhsExpression: 'x*x + y*y',
          rhsExpression: '25',
          operator: ImplicitOperator.equals,
        );
        final sampled = CurveSampling.sampleImplicit(
          ctx,
          series,
          parser,
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );

        expect(sampled.operator, ImplicitOperator.equals);
        expect(sampled.rewrittenExpression, '(x*x + y*y) - (25)');
      },
    );

    test('explicit operator covers all five ImplicitOperator variants', () {
      // Each operator variant must map to its canonical symbol so the
      // implicit renderer can pick the right signFlip for shading.
      final parser = MathParser();
      final viewport = const vp.ViewportSpec(
        xMin: -5,
        xMax: 5,
        yMin: -5,
        yMax: 5,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const size = Size(400, 400);
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      for (final op in ImplicitOperator.values) {
        final series = ImplicitSeries(
          lhsExpression: 'y',
          rhsExpression: '0',
          operator: op,
        );
        final sampled = CurveSampling.sampleImplicit(
          ctx,
          series,
          parser,
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );
        expect(sampled.operator, op, reason: 'for $op');
      }
    });

    test('Saddle cells (cases 5/10) of marching-squares are produced at '
        'x*y = 0 origin', () {
      // f(x,y) = x*y has a saddle at the origin: opposite corners have
      // opposite signs (A and C share one sign, B and D the other), which
      // triggers the two-polygon saddle branches in ImplicitSeriesRenderer
      // (cases 5 and 10), which were never exercised before.
      final parser = MathParser();
      final viewport = const vp.ViewportSpec(
        xMin: -2,
        xMax: 2,
        yMin: -2,
        yMax: 2,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const size = Size(400, 400);
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final series = ImplicitSeries(expression: 'x*y = 0');
      final sampled = CurveSampling.sampleImplicit(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );

      // Walk every cell and confirm at least one hits a saddle index
      // (5 or 10). The cell straddling the origin must: with the centre
      // of the grid at (0, 0), the four corner signs are -, +, -, +
      // → index 10 (B and D positive).
      int saddleCount = 0;
      int index5Count = 0;
      int index10Count = 0;
      for (int yi = 0; yi < sampled.grid.rows - 1; yi++) {
        for (int xi = 0; xi < sampled.grid.columns - 1; xi++) {
          final vA = sampled.grid.values[(yi + 1) * sampled.grid.columns + xi];
          final vB =
              sampled.grid.values[(yi + 1) * sampled.grid.columns + (xi + 1)];
          final vC = sampled.grid.values[yi * sampled.grid.columns + (xi + 1)];
          final vD = sampled.grid.values[yi * sampled.grid.columns + xi];
          if (vA.isNaN || vB.isNaN || vC.isNaN || vD.isNaN) continue;
          int index = 0;
          if (vA >= 0) index |= 1;
          if (vB >= 0) index |= 2;
          if (vC >= 0) index |= 4;
          if (vD >= 0) index |= 8;
          if (index == 5) index5Count++;
          if (index == 10) index10Count++;
        }
      }
      saddleCount = index5Count + index10Count;
      expect(
        saddleCount,
        greaterThan(0),
        reason: 'x*y must produce at least one saddle cell',
      );

      // Paint through the real renderer. The painter's try/catch means
      // a crash here would still surface as a failed assertion.
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final frame = PlotFrame(
        revision: 0,
        series: [SampledImplicitSeriesBridge.build(sampled)],
      );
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

    test('Partial split form asserts', () {
      // Expression is provided but only one of the split-form fields is.
      // The constructor must reject this combination. In debug builds the
      // assert fires first; in release the ArgumentError below does.
      // Accept either so the test pins the contract, not the build mode.
      expect(
        () => ImplicitSeries(expression: 'x', lhsExpression: 'x*x'),
        throwsA(anyOf(isA<AssertionError>(), isA<ArgumentError>())),
      );
      // Split form with all three present but expression also set is
      // also rejected.
      expect(
        () => ImplicitSeries(
          expression: 'x',
          lhsExpression: 'x*x',
          rhsExpression: '1',
          operator: ImplicitOperator.equals,
        ),
        throwsA(anyOf(isA<AssertionError>(), isA<ArgumentError>())),
      );
    });

    test('neither form is rejected', () {
      expect(
        () => ImplicitSeries(),
        throwsA(anyOf(isA<AssertionError>(), isA<ArgumentError>())),
      );
    });
  });
}

/// Bridge: turn a [SampledImplicitSeries] into a [SampledSeries] for the
/// painter. The plotter keeps [SampledImplicitSeries] in the public
/// `plot_frame.dart` library so the painter's switch can dispatch it.
extension SampledImplicitSeriesBridge on SampledImplicitSeries {
  static SampledSeries build(SampledImplicitSeries self) => self;
}
