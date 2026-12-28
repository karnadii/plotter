// Property/fuzz torture for the sampling and rendering seam.
//
// Adversarial expressions and extreme viewports must never throw, produce
// non-finite canvas coordinates, or hang the sampler. Deterministic seed so a
// failure is reproducible.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

const _expressions = <String>[
  'sin(x)',
  '1/sin(1/x)',
  'tan(x^3)',
  '0^0',
  'ln(-x)',
  'sqrt(x-3)',
  'gcd(1e18, -5)',
  'x/(x-1)',
  'exp(1000*x)',
  'sin(1/(x*x))',
  '{x<0: -x; x>=0: x}',
  'x^12 - 3*x^5 + 2',
  'abs(tan(x))',
  'log(x)/log(2)',
];

PlotRenderContext _ctx(vp.ViewportSpec spec) => PlotRenderContext(
  ResolvedConfig(viewport: spec),
  const PanZoom(),
  const Size(320, 240),
);

void main() {
  group('sampler fuzz', () {
    final random = math.Random(20261118);

    test('200 adversarial expression/viewport pairs fail soft', () {
      for (var i = 0; i < 200; i++) {
        final expression = _expressions[random.nextInt(_expressions.length)];
        // Extreme zoom spans from 1e-12 to 1e12 world units.
        final span = math.pow(10, -12 + random.nextInt(25)).toDouble();
        // Keep the center comparable to the span so center±span stays
        // representable (a 1e6 center with a 1e-12 span collapses).
        final center = (random.nextDouble() - 0.5) * 2 * span;
        final spec = vp.ViewportSpec(
          xMin: center - span,
          xMax: center + span,
          yMin: -span,
          yMax: span,
          lockAspectRatio: false,
        );
        final ctx = _ctx(spec);

        final curve = CurveSampling.sampleFunction(
          ctx,
          FunctionSeries(expression: expression),
          MathParser(),
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );

        for (final p in curve.points) {
          if (!p.valid) continue;
          final cx = ctx.mapX(p.x);
          final cy = ctx.mapYForAxis(p.y, YAxisSide.left);
          // mapX/mapY sanitize to finite sentinels; a NaN would mean a
          // poisoned transform leaked through.
          expect(cx.isNaN || cy.isNaN, isFalse, reason: '$expression @ $spec');
        }
      }
    });

    test('degenerate viewport dimensions never throw', () {
      for (final size in const [
        Size.zero,
        Size(0, 240),
        Size(320, 0),
        Size(1, 1),
      ]) {
        final ctx = PlotRenderContext(ResolvedConfig(), const PanZoom(), size);
        final curve = CurveSampling.sampleFunction(
          ctx,
          FunctionSeries(expression: 'sin(x)'),
          MathParser(),
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );
        expect(curve.points, isNotNull);
      }
    });
  });
}
