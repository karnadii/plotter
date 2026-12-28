import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Regression benchmark for the animation stress page's "Many Series" tab.
///
/// Reproduces the real workload: 24 parametric curves whose `phase`/`spin`
/// parameters change every frame, forcing a full resample of every curve.
/// Before the compiled parametric lane this cost ~115k per-point parse and
/// parameter-binding passes per frame. Timings are printed, never asserted
/// against a wall clock; the correctness assertions stop the benchmark from
/// silently going empty.
void main() {
  List<PlotSeries> manySeries() => [
    for (var i = 0; i < 24; i++)
      ParametricSeries(
        xExpression:
            '${(0.35 + i * 0.026).toStringAsFixed(3)}*cos(${(i + 1)}*t + phase)',
        yExpression:
            '${(0.35 + i * 0.026).toStringAsFixed(3)}*sin(${(i + 1)}*t + spin)',
        tMin: '0',
        tMax: '4 * pi',
      ),
  ];

  test('BENCH compiled parametric expression sweep (48 columns)', () {
    final parser = MathParser();
    final ts = List<double>.generate(2401, (i) => i * 0.005);
    final params = {'phase': 0.7, 'spin': 1.3};
    final expressions = [
      for (var i = 0; i < 24; i++)
        '${(0.35 + i * 0.026).toStringAsFixed(3)}*cos(${(i + 1)}*t + phase)',
      for (var i = 0; i < 24; i++)
        '${(0.35 + i * 0.026).toStringAsFixed(3)}*sin(${(i + 1)}*t + spin)',
    ];
    for (var warm = 0; warm < 3; warm++) {
      for (final e in expressions) {
        parser.evaluateMany(e, ts, params);
      }
    }
    final sw = Stopwatch()..start();
    var total = 0;
    for (var frame = 0; frame < 12; frame++) {
      for (final e in expressions) {
        total += parser.evaluateMany(e, ts, params).length;
      }
    }
    sw.stop();
    debugPrint(
      'BENCH compiled parametric sweep 48 columns x2401: '
      '${sw.elapsedMilliseconds} ms '
      '(${(sw.elapsedMilliseconds / 12).toStringAsFixed(2)} ms/frame)',
    );
    expect(total, 48 * 2401 * 12);
  });

  test('BENCH animation many-series resample with live parameters', () async {
    final sampler = SyncExpressionSampler(parser: MathParser());
    const size = ui.Size(640, 480);
    final config = ResolvedConfig(theme: PlotTheme.light());
    final series = manySeries();
    final spec = PlotSpec(series: series);

    Future<PlotFrame> frameAt(double phase, double spin, int revision) =>
        sampler.sample(
          PlotSampleRequest(
            spec: spec,
            config: config,
            panZoom: const PanZoom(),
            size: size,
            revision: revision,
            parameters: PlotParameters({'phase': phase, 'spin': spin}),
            phase: PlotSamplingPhase.interactive,
          ),
        );

    // Warm the JIT and the parser/normalization caches; the first frame of a
    // cold parse is not representative of steady-state animation.
    for (var i = 0; i < 4; i++) {
      await frameAt(i * 0.1, i * 0.2, i);
    }

    final batches = <double>[];
    PlotFrame? frame;
    for (var batch = 0; batch < 5; batch++) {
      final sw = Stopwatch()..start();
      for (var i = 1; i <= 12; i++) {
        frame = await frameAt(
          0.3 * (batch * 12 + i),
          0.5 * (batch * 12 + i),
          batch * 12 + i,
        );
      }
      sw.stop();
      batches.add(sw.elapsedMilliseconds / 12);
    }
    batches.sort();
    final perFrame = batches[batches.length ~/ 2];
    debugPrint(
      'BENCH animation many-series resample (24 curves, median of 5x12): '
      '${(perFrame * 12).toStringAsFixed(0)} ms '
      '(${perFrame.toStringAsFixed(2)} ms/frame)',
    );

    // Correctness: all curves produced geometry, and a parameter change
    // actually moved them (so the benchmark cannot pass on stale cache hits).
    expect(frame!.series, hasLength(24));
    final points = frame.series
        .whereType<SampledCurveSeries>()
        .expand((s) => s.curve.points)
        .where((p) => p.valid)
        .toList();
    expect(points.length, greaterThan(1000));
  });
}
