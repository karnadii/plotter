import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/core/constants.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

// Property-style tests using a hand-rolled `Random` loop.
// Brings in no extra deps; the loop count is small enough that test
// runtime stays under a second. The point is to exercise boundary
// conditions across many random inputs — not to prove correctness.
const int _iterations = 30;

void main() {
  group('CurveSampling properties', () {
    test('flat function produces exactly steps + 1 valid points across random viewports', () {
      final parser = MathParser();
      final rng = Random(0xC0FFEE);
      for (var i = 0; i < _iterations; i++) {
        final xMin = -50.0 + rng.nextDouble() * 100.0;
        final span = 0.5 + rng.nextDouble() * 200.0;
        final xMax = xMin + span;
        final yMin = -15.0 - rng.nextDouble() * 5.0;
        // Keep yMax comfortably above the constant (5)
        // so every sample lands inside the off-canvas tolerance
        // window and contributes a point to the segment. Otherwise
        // the sampler correctly drops off-canvas samples, which
        // is a separate property to test (not this one).
        final yMax = 10.0 + rng.nextDouble() * 5.0;
        final canvasW = 200.0 + rng.nextInt(800).toDouble();
        final canvasH = 200.0 + rng.nextInt(600).toDouble();
        final viewport = vp.ViewportSpec(
          xMin: xMin,
          xMax: xMax,
          yMin: yMin,
          yMax: yMax,
          lockAspectRatio: false,
        );
        final config = ResolvedConfig().copyWith(viewport: viewport);
        final ctx = PlotRenderContext(
          config,
          const PanZoom(),
          Size(canvasW, canvasH),
        );
        // The sampler inflates the eval range and canvas
        // width by overdrawRatio before calling calculateSteps —
        // mirror that math here so we predict the same steps value
        // the sampler uses internally.
        final evalRange = span * (1.0 + 2 * PlotConstants.overdrawRatio);
        final evalWidth = canvasW * (1.0 + 2 * PlotConstants.overdrawRatio);
        final baseSteps = CurveSampling.calculateSteps(evalRange, evalWidth);
        final sampler = CurveSampling.sampleFunction(
          ctx,
          FunctionSeries(expression: '5'),
          parser,
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );
        expect(
          sampler.points.length,
          baseSteps + 1,
          reason: 'iter $i: viewport x[$xMin,$xMax] y[$yMin,$yMax]',
        );
        expect(sampler.points.every((p) => p.valid), isTrue);
        expect(sampler.segmentStarts, equals([0]));
      }
    });

    test(
      'sin(1/x) subdivision cap holds across random windows containing 0',
      () {
        // Oscillates infinitely as x→0. Without the
        // maxSubdivisions guard this would balloon segment counts
        // to thousands. Cap is 4× subdivisions on top of the base
        // samples, so total = baseSteps + 1 + 4*baseSteps = 5*baseSteps + 1.
        final parser = MathParser();
        final rng = Random(0xBADF00D);
        for (var i = 0; i < _iterations; i++) {
          final windowWidth = 0.001 + rng.nextDouble() * 0.5;
          final canvasW = 200.0 + rng.nextInt(800).toDouble();
          final xMin = -windowWidth;
          final xMax = windowWidth;
          final config = ResolvedConfig().copyWith(
            viewport: vp.ViewportSpec(
              xMin: xMin,
              xMax: xMax,
              yMin: -2.0,
              yMax: 2.0,
              lockAspectRatio: false,
            ),
          );
          final ctx = PlotRenderContext(
            config,
            const PanZoom(),
            Size(canvasW, 300),
          );
          final evalRange =
              (xMax - xMin) * (1.0 + 2 * PlotConstants.overdrawRatio);
          final evalWidth = canvasW * (1.0 + 2 * PlotConstants.overdrawRatio);
          final baseSteps = CurveSampling.calculateSteps(evalRange, evalWidth);
          final sampler = CurveSampling.sampleFunction(
            ctx,
            FunctionSeries(expression: 'sin(1/x)'),
            parser,
            PlotParameters.empty,
            holder: CurveCacheHolder(),
          );
          expect(
            sampler.points.length,
            lessThanOrEqualTo(baseSteps * 5 + 1),
            reason: 'iter $i: window=$xMin..$xMax width=$windowWidth',
          );
        }
      },
    );

    test('tan(x) sign flip near pole produces 2+ segments separated by invalid/huge samples', () {
      // The pole of tan is at π/2 + kπ. Walk a window across various
      // poles and verify each produces a segment break.
      final parser = MathParser();
      final rng = Random(0xDEADBEEF);
      for (var i = 0; i < _iterations; i++) {
        final k = -3 + rng.nextInt(7); // covers k=-3..3
        final pole = pi / 2 + k * pi;
        final halfWidth = 0.05 + rng.nextDouble() * 0.3;
        final xMin = pole - halfWidth;
        final xMax = pole + halfWidth;
        final config = ResolvedConfig().copyWith(
          viewport: vp.ViewportSpec(
            xMin: xMin,
            xMax: xMax,
            yMin: -10.0,
            yMax: 10.0,
            lockAspectRatio: false,
          ),
        );
        final ctx = PlotRenderContext(
          config,
          const PanZoom(),
          const Size(800, 600),
        );
        final sampler = CurveSampling.sampleFunction(
          ctx,
          FunctionSeries(expression: 'tan(x)'),
          parser,
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );
        expect(
          sampler.segmentStarts.length,
          greaterThanOrEqualTo(2),
          reason: 'iter $i: pole at $pole (k=$k), no segment break',
        );
        final boundaryIdx = sampler.segmentStarts[1] - 1;
        final boundary = sampler.points[boundaryIdx];
        final next = sampler.points[boundaryIdx + 1];
        expect(
          (boundary.y > 10 && next.y < -10) || !boundary.valid || !next.valid,
          isTrue,
          reason: 'iter $i: both branches leave the window at the pole',
        );
      }
    });

    test('every sample falls within (xMin - margin, xMax + margin) for any input bounds', () {
      // Property: base sample x-coords are within the overdraw
      // margin. Subdivision midpoints are between adjacent samples,
      // so this also covers them transitively.
      final parser = MathParser();
      final rng = Random(0xFEEDFACE);
      for (var i = 0; i < _iterations; i++) {
        final xMin = -50.0 + rng.nextDouble() * 100.0;
        final xMax = xMin + 0.5 + rng.nextDouble() * 100.0;
        final config = ResolvedConfig().copyWith(
          viewport: vp.ViewportSpec(
            xMin: xMin,
            xMax: xMax,
            yMin: -10.0,
            yMax: 10.0,
            lockAspectRatio: false,
          ),
        );
        final ctx = PlotRenderContext(
          config,
          const PanZoom(),
          const Size(400, 300),
        );
        final sampler = CurveSampling.sampleFunction(
          ctx,
          FunctionSeries(expression: 'x*x'),
          parser,
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );
        final margin = (xMax - xMin) * 0.2; // matches overdrawRatio
        for (final pt in sampler.points) {
          expect(
            pt.x,
            greaterThanOrEqualTo(xMin - margin - 1e-9),
            reason: 'iter $i: x=${pt.x} below xMin-margin',
          );
          expect(
            pt.x,
            lessThanOrEqualTo(xMax + margin + 1e-9),
            reason: 'iter $i: x=${pt.x} above xMax+margin',
          );
        }
      }
    });
  });
}
