import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/grid/grid_renderer.dart';

const _major = Color(0xFFFF0000);
const _minor = Color(0xFF00FF00);
const _subMinor = Color(0xFF0000FF);

/// Colors of [grid] at the data points [at], on a 400 x 400 canvas that shows
/// -5 to 5. Null where nothing is painted.
Future<List<Color?>> _colorsAt(PlotGrid grid, List<Offset> at) async {
  final ctx = PlotRenderContext(
    ResolvedConfig(
      viewport: const ViewportSpec(xMin: -5, xMax: 5, yMin: -5, yMax: 5),
      grid: grid,
      chromeConfig: const PlotChromeConfig(opacity: OpacityLayers.opaque),
    ),
    const PanZoom(),
    const Size(400, 400),
  );
  final recorder = PictureRecorder();
  GridRenderer.drawGrid(Canvas(recorder), ctx);
  final image = await recorder.endRecording().toImage(400, 400);
  final bytes = (await image.toByteData())!;
  image.dispose();
  return [
    for (final point in at)
      () {
        final center = ctx.worldToCanvas(point);
        // The strongest of the pixels around the point.
        Color? found;
        for (var dx = -1; dx <= 1; dx++) {
          for (var dy = -1; dy <= 1; dy++) {
            final i =
                ((center.dy.round() + dy) * 400 + center.dx.round() + dx) * 4;
            final color = Color.fromARGB(
              bytes.getUint8(i + 3),
              bytes.getUint8(i),
              bytes.getUint8(i + 1),
              bytes.getUint8(i + 2),
            );
            if (color.a > (found?.a ?? 0)) found = color;
          }
        }
        return found;
      }(),
  ];
}

/// Which of the three colors [color] is mostly made of.
Color? _kind(Color? color) => color == null
    ? null
    : color.r > color.g && color.r > color.b
    ? _major
    : color.g > color.b
    ? _minor
    : _subMinor;

void main() {
  // Between two rings, so that only spokes count.
  Offset spoke(double degrees) =>
      Offset.fromDirection(degrees * math.pi / 180, 4.6);

  test('a polar grid has fine spokes between the others', () async {
    const grid = PolarGrid(
      color: _major,
      minorColor: _minor,
      subMinorColor: _subMinor,
      showSubMinor: true,
      showMinorConcentric: false,
    );
    final colors = await _colorsAt(grid, [
      spoke(30),
      spoke(15),
      spoke(7.5),
      spoke(11),
    ]);
    expect(colors.map(_kind), [_major, _minor, _subMinor, null]);
  });

  test('a polar grid can leave them out', () async {
    const grid = PolarGrid(
      color: _major,
      minorColor: _minor,
      showMinorConcentric: false,
      showMinorRadial: false,
    );
    final colors = await _colorsAt(grid, [spoke(30), spoke(15)]);
    expect(colors.map(_kind), [_major, null]);
  });
}
