// A plotted odd root of a negative number is the real root (Desmos draws the
// cube root over the whole axis) and must resample in milliseconds: the stock
// evaluator took ~260 ms per negative sample here and returned NaN.
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

Future<SampledCurve> _sample(String expression) async {
  final frame = await SyncExpressionSampler().sample(
    PlotSampleRequest(
      spec: PlotSpec(series: [FunctionSeries(expression: expression)]),
      config: ResolvedConfig().copyWith(
        viewport: const ViewportSpec(
          xMin: -8,
          xMax: 8,
          yMin: -4,
          yMax: 4,
          lockAspectRatio: false,
        ),
      ),
      panZoom: const PanZoom(),
      size: const Size(800, 600),
      revision: 1,
    ),
  );
  return (frame.series.single as SampledCurveSeries).curve;
}

void main() {
  test(
    'x^(1/3) is drawn on both sides of the axis and passes through 0',
    () async {
      final sw = Stopwatch()..start();
      final curve = await _sample('x^(1/3)');
      sw.stop();

      final valid = curve.points.where((p) => p.valid).toList();
      final negative = valid.where((p) => p.x < -0.5).toList();
      final positive = valid.where((p) => p.x > 0.5).toList();
      expect(negative, isNotEmpty, reason: 'negative side must be drawn');
      expect(positive, isNotEmpty);
      for (final p in valid.where((p) => p.x.abs() > 0.01)) {
        final expected = p.x < 0
            ? -math.pow(-p.x, 1 / 3)
            : math.pow(p.x, 1 / 3);
        expect(p.y, closeTo(expected, 1e-9), reason: 'x=${p.x}');
      }
      // Odd function: one connected stroke through the origin.
      expect(curve.segmentStarts.length, 1);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    },
  );

  test(
    'x^(2/3) is symmetric (unchanged) and x^(1/2) stays one-sided',
    () async {
      final symmetric = await _sample('x^(2/3)');
      expect(symmetric.points.where((p) => p.valid && p.x < -0.5), isNotEmpty);
      final sqrtLike = await _sample('x^(1/2)');
      expect(sqrtLike.points.where((p) => p.valid && p.x < 0), isEmpty);
    },
  );

  test('nrt(3, x) plots the same real cube root as x^(1/3)', () async {
    final root = await _sample('nrt(3, x)');
    final power = await _sample('x^(1/3)');
    final rootPoints = root.points.where((p) => p.valid).toList();
    expect(rootPoints.where((p) => p.x < -0.5), isNotEmpty);
    expect(root.segmentStarts.length, 1);
    final byX = {for (final p in power.points.where((p) => p.valid)) p.x: p.y};
    var compared = 0;
    for (final p in rootPoints) {
      final other = byX[p.x];
      if (other == null) continue;
      expect(p.y, closeTo(other, 1e-9), reason: 'x=${p.x}');
      compared++;
    }
    expect(compared, greaterThan(100));
  });

  test('nrt(2, x) and sqrt(x) stay one-sided', () async {
    for (final e in ['nrt(2, x)', 'sqrt(x)', 'nrt(4, x)']) {
      final curve = await _sample(e);
      expect(curve.points.where((p) => p.valid && p.x < 0), isEmpty, reason: e);
    }
  });
}
