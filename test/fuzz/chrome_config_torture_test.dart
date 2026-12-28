// Torture tests for randomized chrome configuration combinations painted
// offscreen. Deterministic seed; covers degenerate canvases and the new DMS /
// polar-density / dash-style paths together.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

void main() {
  final random = math.Random(20261128);

  double step() => switch (random.nextInt(7)) {
    0 => 0.0,
    1 => -1,
    2 => double.nan,
    3 => double.infinity,
    4 => 1e-12,
    5 => math.pi / 2,
    _ => 1 + random.nextDouble() * 10,
  };

  test('randomized chrome configs paint without throwing', () {
    const sizes = <Size>[
      Size(0, 0),
      Size(1, 1),
      Size(200, 200),
      Size(640, 480),
    ];
    for (var i = 0; i < 300; i++) {
      final size = sizes[random.nextInt(sizes.length)];
      final lineStyle =
          PlotLineStyle.values[random.nextInt(PlotLineStyle.values.length)];
      final angleUnit =
          AngleUnit.values[random.nextInt(AngleUnit.values.length)];
      final minorSubdivisions = random.nextBool()
          ? 2 + random.nextInt(5)
          : null;
      final grid = switch (random.nextInt(5)) {
        0 => PlotGrid.none,
        1 => CartesianGrid(
          showMinor: random.nextBool(),
          minorSubdivisions: minorSubdivisions,
          lineStyle: lineStyle,
        ),
        2 => PolarGrid(
          showMinor: random.nextBool(),
          minorSubdivisions: minorSubdivisions,
          lineStyle: lineStyle,
          radialLineCount: 1 + random.nextInt(120),
        ),
        3 => const DotGrid(),
        _ => IsometricGrid(
          showMinor: random.nextBool(),
          minorSubdivisions: minorSubdivisions,
          lineStyle: lineStyle,
        ),
      };
      final axis = AxisStyle(
        showSpine: random.nextBool(),
        showTickLabels: random.nextBool(),
        arrows:
            ArrowDirection.values[random.nextInt(ArrowDirection.values.length)],
        step: random.nextBool() ? step() : null,
        usePiLabels: random.nextBool(),
        lineStyle: lineStyle,
        spineExtent: AxisSpineExtent.values[random.nextInt(2)],
        arrowHead: ArrowHeadStyle.values[random.nextInt(2)],
        showMinorTicks: random.nextBool(),
      );
      final config = ResolvedConfig(
        viewport: ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: random.nextBool(),
        ),
        grid: grid,
        xAxis: axis,
        yAxis: axis,
        scale: ScaleSpec(angleUnit: angleUnit),
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      expect(
        () => StaticPlotPainter(
          frame: PlotFrame(revision: i, series: const []),
          config: config,
          panZoom: const PanZoom(),
        ).paint(canvas, size),
        returnsNormally,
        reason:
            'case $i: ${grid.runtimeType} / $lineStyle / $angleUnit / $size',
      );
      recorder.endRecording();
    }
  });
}
