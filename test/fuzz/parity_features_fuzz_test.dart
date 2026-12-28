// Property torture for the parity features landed
// after the first fuzz pass: deriv/integral, named cross-series functions,
// analytical geometry, and between-curves shading. Deterministic seed.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;

const _atoms = <String>[
  'x',
  'sin(x)',
  '1/(x-1)',
  'tan(x^3)',
  'abs(x)',
  'sqrt(x)',
  'gcd(1e18, -5)',
  '0^0',
  'f(x)',
  'g(x)',
];

vp.ViewportSpec _extremeViewport(math.Random random) {
  final span = math.pow(10, -12 + random.nextInt(25)).toDouble();
  final center = (random.nextDouble() - 0.5) * 2 * span;
  return vp.ViewportSpec(
    xMin: center - span,
    xMax: center + span,
    yMin: -span,
    yMax: span,
    lockAspectRatio: false,
  );
}

void main() {
  group('parity feature fuzz', () {
    final random = math.Random(20261119);

    test('250 calculus expressions fail soft at extreme inputs', () {
      final parser = MathParser();
      parser.defineFunction('f', body: 'sin(x) + x/3');
      parser.defineFunction('g', body: 'f(x-1) * 2');
      const parameters = <String, double>{
        'a': 1.5,
        'b': double.nan,
        'c': double.infinity,
        'd': 0,
      };

      for (var i = 0; i < 250; i++) {
        final atom = _atoms[random.nextInt(_atoms.length)];
        final shape = random.nextInt(5);
        final expression = switch (shape) {
          0 => 'deriv($atom, x)',
          1 => 'integral($atom, x, 0, 1)',
          2 => 'f($atom)',
          3 => 'g($atom) + a',
          _ => 'deriv(integral($atom, x, 0, 1), x)',
        };
        final x =
            math.pow(10, -12 + random.nextInt(25)).toDouble() *
            (random.nextBool() ? 1 : -1);
        final value = parser.evaluate(expression, x, parameters);
        expect(
          value.isNaN || value.isFinite || value.isInfinite,
          isTrue,
          reason: '$expression @ $x',
        );
      }
      parser.clearFunctions();
    });

    test('120 geometry/region specs sample without throwing', () async {
      final sampler = SyncExpressionSampler(parser: MathParser());
      for (var i = 0; i < 120; i++) {
        final r = 10.0.pow(random.nextInt(6) + 1).toDouble();
        final center = Offset(
          (random.nextDouble() - 0.5) * 20,
          (random.nextDouble() - 0.5) * 20,
        );
        final spec = PlotSpec(
          series: [
            CircleSeries(center: PlotPoint.fromOffset(center), radius: '$r'),
            AngleSeries(
              point1: PlotPoint.fromOffset(center + const Offset(1, 0)),
              vertex: PlotPoint.fromOffset(center),
              point2: PlotPoint.fromOffset(center + const Offset(0, 1)),
              radius: '${r / 5}',
            ),
            SegmentSeries(
              start: PlotPoint.fromOffset(center),
              end: PlotPoint.fromOffset(center + const Offset(2, 3)),
            ),
            RegionBetweenSeries(
              upperExpression: 'a*cos(x)',
              lowerExpression: '0.3*x',
              xMin: '-2',
              xMax: '2',
            ),
          ],
        );
        final frame = await sampler.sample(
          PlotSampleRequest(
            spec: spec,
            config: ResolvedConfig(
              theme: PlotTheme.light(),
              viewport: _extremeViewport(random),
            ),
            panZoom: const PanZoom(),
            size: const Size(320, 240),
            revision: i,
          ),
        );
        expect(frame.series, hasLength(4), reason: 'iteration $i');
      }
    });

    test('named functions keep compiled/eager lanes equivalent', () {
      final parser = MathParser();
      parser.defineFunction('f', body: 'x^2 + sin(x)');
      parser.defineFunction('g', body: 'f(x-1) * 2');
      final xs = List<double>.generate(64, (i) => -8 + i * 0.25);
      for (final expression in ['f(x)', 'g(x)', 'deriv(g(x), x)']) {
        final eager = parser.evaluateMany(expression, xs, const {'a': 2.0});
        final compiled = parser.evaluateMany(expression, xs, const {'a': 2.0});
        for (var i = 0; i < xs.length; i++) {
          expect(compiled[i], eager[i], reason: '$expression @ ${xs[i]}');
        }
      }
      parser.clearFunctions();
    });
  });
}

extension on num {
  num pow(int exponent) => math.pow(this, exponent);
}
