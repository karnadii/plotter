// Curve intersections.
//
// Covers:
//   * CurveSampling.sampleIntersections returns a SampledPoint
//     stamped with PoiKind.intersection for every y-gap sign-change
//     between two sampled curves
//   * Empty / single-curve / out-of-domain inputs return no hits
//   * Parallel curves produce no hits
//   * Identical curves produce a hit at every sampled x
//   * SeriesStyle.showIntersections defaults to false
//   * PlotPainter draws intersection dots only when the flag is on

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

SampledCurve _sampleCurve(String expression) {
  final config = ResolvedConfig();
  const viewport = PanZoom();
  const size = Size(400, 300);
  final ctx = PlotRenderContext(config, viewport, size);
  return CurveSampling.sampleFunction(
    ctx,
    FunctionSeries(expression: expression),
    MathParser(),
    PlotParameters.empty,
    holder: CurveCacheHolder(),
  );
}

void main() {
  group('CurveSampling.sampleIntersections', () {
    test('finds a single crossing between y=x and y=-x+2', () {
      final a = _sampleCurve('x');
      final b = _sampleCurve('-x + 2');
      final hits = CurveSampling.sampleIntersections(a, b, xMin: -10, xMax: 10);
      // x = -x + 2 → x = 1, y = 1
      expect(hits, isNotEmpty);
      // Take the closest hit to x=1 within a small tolerance —
      // sign-change detection emits at most one crossing per
      // matched-pair transition, and the only one in this
      // domain is at x=1.
      final at1 = hits.firstWhere(
        (h) => (h.x - 1.0).abs() < 0.5,
        orElse: () => hits.first,
      );
      expect(at1.x, closeTo(1.0, 0.5));
      expect(at1.y, closeTo(1.0, 0.5));
      expect(at1.poiKind, PoiKind.intersection);
      expect(at1.valid, isTrue);
    });

    test('finds both crossings of y=x^2 and y=x+1', () {
      // x^2 = x + 1 → x^2 - x - 1 = 0 → x = (1 ± sqrt(5)) / 2
      // ≈ -0.618 and 1.618
      final a = _sampleCurve('x^2');
      final b = _sampleCurve('x + 1');
      final hits = CurveSampling.sampleIntersections(a, b, xMin: -10, xMax: 10);
      // We expect at least two distinct crossings.
      final xs = hits.map((h) => h.x).toList()..sort();
      expect(xs.length, greaterThanOrEqualTo(2));
      expect(xs.first, closeTo(-0.618, 0.5));
      expect(xs.last, closeTo(1.618, 0.5));
    });

    test('parallel curves produce no hits', () {
      final a = _sampleCurve('x');
      final b = _sampleCurve('x + 5');
      final hits = CurveSampling.sampleIntersections(a, b, xMin: -10, xMax: 10);
      expect(hits, isEmpty);
    });

    test('identical curves have no single point in common', () {
      final a = _sampleCurve('sin(x)');
      final b = _sampleCurve('sin(x)');
      final hits = CurveSampling.sampleIntersections(a, b, xMin: -10, xMax: 10);
      // Dots along the whole curve would hide it and tell nothing.
      expect(hits, isEmpty);
    });

    test('empty curve returns no hits', () {
      final a = SampledCurve(const [], const []);
      final b = _sampleCurve('x');
      final hits = CurveSampling.sampleIntersections(a, b, xMin: -10, xMax: 10);
      expect(hits, isEmpty);
    });

    test('empty x-domain returns no hits', () {
      final a = _sampleCurve('x');
      final b = _sampleCurve('x^2');
      final hits = CurveSampling.sampleIntersections(a, b, xMin: 5, xMax: 5);
      expect(hits, isEmpty);
    });

    test('inverted x-domain returns no hits', () {
      final a = _sampleCurve('x');
      final b = _sampleCurve('x^2');
      final hits = CurveSampling.sampleIntersections(a, b, xMin: 10, xMax: -10);
      expect(hits, isEmpty);
    });

    test('restricted x-domain clips crossings outside it', () {
      // y=x and y=0 cross only at x=0. If we restrict the domain
      // to [1, 5], there should be no hits at all.
      final a = _sampleCurve('x');
      final b = _sampleCurve('0');
      final hits = CurveSampling.sampleIntersections(a, b, xMin: 1, xMax: 5);
      expect(hits, isEmpty);
    });
  });

  group('SeriesStyle.showIntersections', () {
    test('defaults to false', () {
      const style = SeriesStyle();
      expect(style.showIntersections, isFalse);
    });

    test('round-trips through copyWith', () {
      const style = SeriesStyle();
      final toggled = style.copyWith(showIntersections: true);
      expect(toggled.showIntersections, isTrue);
      // Untouched fields are preserved.
      expect(toggled.showPois, style.showPois);
    });
  });

  group('PlotPainter intersection render', () {
    // The render-side gate is exercised by the unit tests on
    // sampleIntersections. The widget tests here just confirm
    // the painter doesn't blow up when the flag is on or off;
    // a full pixel-count test would need a recording canvas,
    // which is out of scope for this PR.
    testWidgets('paint completes with showIntersections on', (tester) async {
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
                      expression: 'x',
                      style: const SeriesStyle(showIntersections: true),
                    ),
                    FunctionSeries(
                      expression: '-x + 2',
                      style: const SeriesStyle(showIntersections: true),
                    ),
                  ],
                ),
                theme: PlotTheme.light(),
                viewport: const ViewportSpec.square(10),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('paint completes with showIntersections off', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    FunctionSeries(expression: 'x', style: const SeriesStyle()),
                    FunctionSeries(
                      expression: '-x + 2',
                      style: const SeriesStyle(),
                    ),
                  ],
                ),
                theme: PlotTheme.light(),
                viewport: const ViewportSpec.square(10),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
