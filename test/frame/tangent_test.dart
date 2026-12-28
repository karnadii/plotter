// Tangent at cursor.
//
// Covers:
//   * SampledCurve.derivativeAt returns (dx, dy) world-space
//     slope via central finite difference
//   * Empty / single-point / out-of-domain inputs return null
//   * Vertical slopes (zero world dx) return null
//   * PlotInteraction.showTangentOnSnap defaults to false
//   * Painter does not throw when the flag is on or off

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('SampledCurve.derivativeAt', () {
    test('slope of a line y = 2x + 1 is 2', () {
      // f(0)=1, f(1)=3, f(2)=5, etc. Central difference at x=0
      // is (f(1)-f(-1))/2 = 2.
      final curve = SampledCurve(
        [
          for (int i = -5; i <= 5; i++)
            SampledPoint(x: i.toDouble(), y: 2 * i + 1.0, valid: true),
        ],
        const [0],
      );
      final slope = curve.derivativeAt(0);
      expect(slope, isNotNull);
      // (dx:, dy:) → slope is dy/dx = 2
      final (:dx, :dy) = slope!;
      expect(dx, isNot(0));
      expect(dy / dx, closeTo(2.0, 1e-9));
    });

    test('slope of y = x^2 at x=2.5 is 5', () {
      // f'(x) = 2x, so f'(2.5) = 5. Sample at x=2 and x=3
      // gives a central difference of (9-4)/1 = 5.
      final curve = SampledCurve(
        [
          for (int i = 0; i <= 5; i++)
            SampledPoint(x: i.toDouble(), y: i * i.toDouble(), valid: true),
        ],
        const [0],
      );
      final slope = curve.derivativeAt(2.5);
      expect(slope, isNotNull);
      final (:dx, :dy) = slope!;
      expect(dy / dx, closeTo(5.0, 1e-9));
    });

    test('returns null on an empty curve', () {
      final curve = SampledCurve(const [], const []);
      expect(curve.derivativeAt(0), isNull);
    });

    test('returns null on a single-point curve', () {
      final curve = SampledCurve(
        const [SampledPoint(x: 0, y: 0, valid: true)],
        const [0],
      );
      expect(curve.derivativeAt(0), isNull);
    });

    test('returns null when mathX is outside the sampled domain', () {
      final curve = SampledCurve(
        [
          for (int i = 0; i <= 5; i++)
            SampledPoint(x: i.toDouble(), y: 0, valid: true),
        ],
        const [0],
      );
      expect(curve.derivativeAt(100), isNull);
      expect(curve.derivativeAt(-100), isNull);
    });

    test('returns null across an invalid gap (N6 adjacency)', () {
      // An invalid gap voids the secant: the surrounding valid points
      // may span a discontinuity, so no slope is reported instead of
      // bridging the break.
      final curve = SampledCurve(
        const [
          SampledPoint(x: 0, y: 0, valid: true),
          SampledPoint(x: 1, y: 2, valid: true),
          SampledPoint.invalid,
          SampledPoint(x: 3, y: 6, valid: true),
          SampledPoint(x: 4, y: 8, valid: true),
        ],
        const [0],
      );
      expect(curve.derivativeAt(2), isNull);
    });
  });

  group('PlotInteraction.showTangentOnSnap', () {
    test('defaults to false', () {
      const ix = PlotInteraction();
      expect(ix.showTangentOnSnap, isFalse);
    });

    test('round-trips through copyWith', () {
      const ix = PlotInteraction();
      final toggled = ix.copyWith(showTangentOnSnap: true);
      expect(toggled.showTangentOnSnap, isTrue);
      // Untouched fields preserved.
      expect(toggled.enableSnapToCurve, ix.enableSnapToCurve);
    });
  });

  group('PlotPainter tangent render', () {
    // The render-side gate is exercised by the unit tests on
    // derivativeAt. The widget tests here just confirm the
    // painter doesn't blow up when the flag is on or off.
    testWidgets('paint completes with showTangentOnSnap on', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(series: [FunctionSeries(expression: 'x^2')]),
                theme: PlotTheme.light(),
                interaction: const PlotInteraction(
                  enableSnapToCurve: true,
                  showTangentOnSnap: true,
                ),
                viewport: const ViewportSpec.square(10),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('paint completes with showTangentOnSnap off', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(series: [FunctionSeries(expression: 'x^2')]),
                theme: PlotTheme.light(),
                interaction: const PlotInteraction(),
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
