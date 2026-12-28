import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

/// Paint-only cost of the chrome and of the series renderers that issue the
/// most canvas work, on a settled frame at 800x600.
///
/// Every iteration paints a *panned* viewport, the way a gesture frame does,
/// so projection caches keyed on the render context miss as they would in
/// the app. Painting records into a `PictureRecorder` (no raster), so this
/// measures Dart-side work: path building, text layout, draw-call issue.
///
/// Timings are reported, never asserted (shared runners are noisy); the
/// assertions only keep the workload honest.
const ui.Size _size = ui.Size(800, 600);
const int _warmup = 4;
const int _iterations = 24;

final ResolvedConfig _config = ResolvedConfig().copyWith(
  viewport: const ViewportSpec(
    xMin: -10,
    xMax: 10,
    yMin: -7.5,
    yMax: 7.5,
    lockAspectRatio: false,
  ),
);

Future<PlotFrame> _sample(List<PlotSeries> series) {
  final sampler = SyncExpressionSampler(parser: MathParser());
  return sampler.sample(
    PlotSampleRequest(
      spec: PlotSpec(series: series),
      config: _config,
      panZoom: const PanZoom(),
      size: _size,
      revision: 1,
      parameters: PlotParameters(const {'a': 1.5, 'phase': 0.3}),
    ),
  );
}

PanZoom _panned(int i) => PanZoom(panX: 0.004 * i, panY: -0.002 * i);

/// Median ms per paint over [_iterations] panned paints.
double _time(void Function(ui.Canvas canvas, int i) paint) {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  for (var i = 0; i < _warmup; i++) {
    paint(canvas, i);
  }
  final samples = <double>[];
  for (var i = 0; i < _iterations; i++) {
    final sw = Stopwatch()..start();
    paint(canvas, _warmup + i);
    sw.stop();
    samples.add(sw.elapsedMicroseconds / 1000);
  }
  recorder.endRecording().dispose();
  samples.sort();
  return samples[samples.length ~/ 2];
}

void _report(String name, double ms) => debugPrint(
  'BENCH PAINT $name: ${ms.toStringAsFixed(2)} ms/paint '
  '(${(1000 / ms).toStringAsFixed(0)} FPS, debug JIT)',
);

Future<void> _series(String name, List<PlotSeries> series) async {
  final frame = await _sample(series);
  expect(frame.series, hasLength(series.length));
  final ms = _time((canvas, i) {
    final viewport = _panned(i);
    StaticPlotPainter(
      frame: frame,
      config: _config,
      panZoom: viewport,
      ctx: PlotRenderContext(_config, viewport, _size),
    ).paint(canvas, _size);
  });
  _report(name, ms);
}

void main() {
  test('BENCH PAINT chrome (grid, axes, tick labels)', () {
    final ms = _time((canvas, i) {
      final viewport = _panned(i);
      ChromePlotPainter(
        config: _config,
        panZoom: viewport,
        ctx: PlotRenderContext(_config, viewport, _size),
      ).paint(canvas, _size);
    });
    _report('chrome', ms);
  });

  test('BENCH PAINT function curves x4', () async {
    await _series('4 function curves', [
      FunctionSeries(expression: 'sin(x)'),
      FunctionSeries(expression: 'cos(x) * a'),
      FunctionSeries(expression: 'x / 3'),
      FunctionSeries(expression: 'sin(2*x) / 2'),
    ]);
  });

  test('BENCH PAINT heatmap', () async {
    await _series('heatmap', [HeatmapSeries(expression: 'sin(x)*cos(y)')]);
  });

  test('BENCH PAINT heatmap 200x200', () async {
    await _series('heatmap 200x200', [
      HeatmapSeries(expression: 'sin(x)*cos(y)', resolution: 200),
    ]);
  });

  test('BENCH PAINT implicit (equation)', () async {
    await _series('implicit equation', [
      ImplicitSeries(expression: 'x^2 + y^2 - 25'),
    ]);
  });

  test('BENCH PAINT implicit (strict inequality, dashed boundary)', () async {
    await _series('implicit strict inequality', [
      ImplicitSeries(expression: 'y < sin(x) * 3'),
    ]);
  });

  test('BENCH PAINT vector field', () async {
    await _series('vector field', [
      VectorFieldSeries(dxExpression: '-y', dyExpression: 'x'),
    ]);
  });

  test('BENCH PAINT slope field', () async {
    await _series('slope field', [SlopeFieldSeries(expression: 'x - y')]);
  });

  test('BENCH PAINT contour', () async {
    await _series('contour', [ContourSeries(expression: 'sin(x)*cos(y)')]);
  });
}
