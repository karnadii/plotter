import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Pole detection must not scale with the window. The
/// magnitude detectors compare against window-sized bounds, so zoomed
/// out they go blind and poles draw streaks. The scale-free spike
/// detector (bin slope vs running trend + strict sign flip) breaks
/// every pole at any zoom.
///
/// Scan helper: no emitted segment may strictly contain a pole in its
/// interior. Endpoints may touch pole bins; interiors must not cross.
SampledCurve _tan(double xR, double yR) {
  final viewport = vp.ViewportSpec(
    xMin: -xR,
    xMax: xR,
    yMin: -yR,
    yMax: yR,
    lockAspectRatio: false,
  );
  final config = ResolvedConfig().copyWith(viewport: viewport);
  final ctx = PlotRenderContext(config, const PanZoom(), const Size(400, 400));
  return CurveSampling.sampleFunction(
    ctx,
    FunctionSeries(expression: 'tan(x)'),
    MathParser(),
    PlotParameters.empty,
    holder: CurveCacheHolder(),
  );
}

int _spannedPoles(SampledCurve s, double xR) {
  final poles = [for (var k = -40; k <= 40; k++) math.pi / 2 + k * math.pi]
      .where((p) => p > -xR && p < xR);
  final starts = [...s.segmentStarts, s.points.length];
  var spanned = 0;
  for (var i = 0; i < s.segmentStarts.length; i++) {
    var e = starts[i + 1] - 1;
    while (e > starts[i] && !s.points[e].valid) {
      e--;
    }
    final a = s.points[starts[i]].x;
    final b = s.points[e].x;
    spanned += poles.where((p) => p > a && p < b).length;
  }
  return spanned;
}

void main() {
  group('zoomed-out pole breaks', () {
    test('tan at x±100 spans no poles', () {
      final s = _tan(100, 100);
      expect(s.points, isNotEmpty);
      // Pre-fix: 38 of 64 poles spanned by streak segments.
      expect(_spannedPoles(s, 100), 0);
    });

    test('tan at x±10 spans no poles', () {
      expect(_spannedPoles(_tan(10, 100), 10), 0);
    });

    test('smooth fast oscillation keeps single segment', () {
      // 10·sin(30x): flips every few bins but slope ratios stay ~1, so
      // the spike detector must stay quiet (no false breaks).
      const viewport = vp.ViewportSpec(
        xMin: -10,
        xMax: 10,
        yMin: -100,
        yMax: 100,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(400, 400),
      );
      final s = CurveSampling.sampleFunction(
        ctx,
        FunctionSeries(expression: '10 * sin(30 * x)'),
        MathParser(),
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );
      expect(s.segmentStarts, [0]);
    });

    test('settled batch sampling does not cut a smooth sinc curve', () async {
      const viewport = vp.ViewportSpec(
        xMin: -10,
        xMax: 10,
        yMin: -10,
        yMax: 12,
        lockAspectRatio: false,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(480, 300),
      );
      final s = await CurveSampling.sampleFunctionBatchAsync(
        ctx: ctx,
        series: FunctionSeries(expression: 'sin(100*x)/x'),
        evalBatch: (_, xs) async => [
          for (final x in xs) x == 0 ? 100 : math.sin(100 * x) / x,
        ],
      );

      expect(s.segmentStarts, [0]);
    });
  });
}
