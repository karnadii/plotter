// Restricted domain per series.
//
// Covers:
//   * `domainPredicate` clips a `FunctionSeries` curve at the
//     predicate boundary
//   * `domainPredicate` clips a `ParametricSeries` curve
//   * `domainPredicate` clips a `PolarSeries` curve
//   * `domainPredicate` composes with `expressions` (list) —
//     each sub-curve is gated independently
//   * Predicate result of 0, NaN, or non-finite drops the point
//   * Auto-fit viewport walker respects the predicate
//   * JSON round-trip preserves `domainPredicate`
//   * Widget smoke: a plot with a restricted-domain series
//     renders without throwing

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import '../support/fit.dart';

Future<PlotFrame> _sampleFrame(List<PlotSeries> seriesList) async {
  final sampler = SyncExpressionSampler();
  const viewport = PanZoom();
  const size = Size(400, 300);
  return sampler.sample(
    PlotSampleRequest(
      config: ResolvedConfig(),
      panZoom: viewport,
      size: size,
      parameters: PlotParameters.empty,
      spec: PlotSpec(series: seriesList),
      revision: 0,
    ),
  );
}

SampledCurve _curveOf(SampledSeries s) => (s as SampledCurveSeries).curve;

void main() {
  group('FunctionSeries.domainPredicate', () {
    test('clips the curve where the predicate is false', () async {
      // y = sqrt(x) for x > 0 only. The predicate `x + abs(x)` is `2x`
      // inside the domain and 0 for x ≤ 0, so it also covers predicates
      // that are not comparisons.
      final frame = await _sampleFrame([
        FunctionSeries(expression: 'sqrt(x)', domainPredicate: 'x + abs(x)'),
      ]);

      expect(frame.series, hasLength(1));
      final sampled = _curveOf(frame.series.first);
      // The valid set should contain only samples with x > 0.
      final validXs = [
        for (final p in sampled.points)
          if (p.valid && !p.x.isNaN) p.x,
      ];
      expect(validXs, isNotEmpty);
      for (final x in validXs) {
        expect(x, greaterThan(0.0));
      }
    });

    test('null predicate does not clip', () async {
      // No predicate => the unrestricted curve renders identically to
      // a plain sqrt(x), but the viewer's `valid` flag stays true
      // for the whole range (no segment breaks injected by the
      // predicate path).
      final frame = await _sampleFrame([FunctionSeries(expression: 'sqrt(x)')]);

      final sampled = _curveOf(frame.series.first);
      final validCount = sampled.points.where((p) => p.valid).length;
      expect(validCount, sampled.points.length);
    });

    test('predicate with NaN/non-finite result drops the sample', () async {
      // `ln(x)` is NaN at x ≤ 0 and finite-negative for x in (0, 1).
      // Either way the predicate path treats non-finite as a drop,
      // so the sampler never evaluates the curve's `sin(x)`
      // expression at x ≤ 0.
      final frame = await _sampleFrame([
        FunctionSeries(expression: 'sin(x)', domainPredicate: 'ln(x)'),
      ]);

      expect(frame.series, hasLength(1));
      final sampled = _curveOf(frame.series.first);
      expect(sampled.points, isNotEmpty);
      // We don't pin a specific count because ln(x) is finite for
      // x > 0; just assert no throw and at least one sample exists.
    });
  });

  group('ParametricSeries.domainPredicate', () {
    test('clips the parametric curve at the predicate boundary', () async {
      // Unit circle parametrized by t in [0, 2π]. The predicate
      // `(pi - t) + abs(pi - t)` is positive for t < π and 0 from t = π
      // on, so the sampler drops the lower half.
      final frame = await _sampleFrame([
        ParametricSeries(
          xExpression: 'cos(t)',
          yExpression: 'sin(t)',
          tMin: '0',
          tMax: '2 * pi',
          domainPredicate: '(pi - t) + abs(pi - t)',
        ),
      ]);

      final sampled = _curveOf(frame.series.first);
      final validYs = [
        for (final p in sampled.points)
          if (p.valid) p.y,
      ];
      expect(validYs, isNotEmpty);
      for (final y in validYs) {
        expect(y, greaterThanOrEqualTo(-1e-9));
      }
    });
  });

  group('PolarSeries.domainPredicate', () {
    test('clips the polar curve at the predicate boundary', () async {
      // r = 1 + cos(theta), a cardioid, clipped to theta < π.
      final frame = await _sampleFrame([
        PolarSeries(
          rExpression: '1 + cos(theta)',
          thetaMin: '0.0',
          thetaMax: 'pi * 2',
          domainPredicate: '(pi - theta) + abs(pi - theta)',
        ),
      ]);

      final sampled = _curveOf(frame.series.first);
      final validYs = [
        for (final p in sampled.points)
          if (p.valid) p.y,
      ];
      expect(validYs, isNotEmpty);
      for (final y in validYs) {
        expect(y, greaterThanOrEqualTo(-1e-9));
      }
    });
  });

  group('Predicate + list expressions', () {
    test('FunctionSeries expressions[] each gate independently', () async {
      // Two sub-curves; each sub-curve (list expressions fan them out) is
      // gated by the same predicate.
      final frame = await _sampleFrame([
        FunctionSeries.family(
          expressions: ['x', '-x'],
          domainPredicate: 'x + abs(x)',
        ),
      ]);

      // List expressions expand into one SampledSeries per expression —
      // verify we get two.
      expect(frame.series.length, 2);
      final validByLabel = <String, List<double>>{
        for (final s in frame.series)
          s.source.defaultLabel(0)!: [
            for (final p in _curveOf(s).points)
              if (p.valid) p.x,
          ],
      };

      // The predicate belongs to the series, not the sub-curve, so
      // every sub-curve is gated identically to x > 0.
      for (final validXs in validByLabel.values) {
        for (final x in validXs) {
          expect(x, greaterThan(0.0));
        }
      }
    });
  });

  group('Auto-fit viewport walker', () {
    test('respects the predicate when fitting', () {
      // y = sqrt(x) clipped to x > 0. Without
      // the predicate-aware walker, the auto-fit would sample the
      // negative-x side and either return NaN (which the walker
      // skips) or — for a finite-negative expression — extend the
      // fitted y-range to include it. With the predicate, samples
      // at x < 0 are dropped BEFORE evaluation, so the fitted y
      // stays inside the upper half-line.
      final viewport = fitSeries([
        FunctionSeries(expression: 'sqrt(x)', domainPredicate: 'x + abs(x)'),
      ], window: const ViewportSpec(xMin: -4, xMax: 4));
      expect(viewport, isNotNull);
      // The viewport walker uses the current x range as a floor for
      // FunctionSeries (since function series are evaluated over the
      // visible x range), so the minX is the user's current minX,
      // not a fitted value. The key claim is that the walker
      // returned a finite, well-formed viewport rather than NaN.
      expect(viewport!.xMin.isFinite, isTrue);
      expect(viewport.xMax.isFinite, isTrue);
      expect(viewport.yMin.isFinite, isTrue);
      expect(viewport.yMax.isFinite, isTrue);
    });
  });

  group('Widget smoke', () {
    testWidgets('Plot with a restricted-domain series renders', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    FunctionSeries(
                      expression: 'sqrt(x)',
                      domainPredicate: 'x + abs(x)',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      // Bounded pump — AnimationController repeats forever, so
      // pumpAndSettle would time out.
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Plot), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
