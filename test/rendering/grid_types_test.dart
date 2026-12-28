import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/grid/grid_renderer.dart';

const _coarseEngine = PlotChromeConfig(
  opacity: OpacityLayers.opaque,
  targetPixelGap: 120,
  smallCanvasGap: 120,
);

/// Guard for the 1.3.3 split: the four layout painters live in separate
/// `part of grid_renderer.dart` files but must still dispatch from the one
/// public [GridRenderer] entry point with identical output.
void main() {
  Future<int> inkPixels(PlotGrid grid, {ScaleSpec? scale}) async {
    const size = Size(160, 160);
    final config = ResolvedConfig(
      chromeConfig: _coarseEngine,
      viewport: const ViewportSpec(
        xMin: -5,
        xMax: 5,
        yMin: 0.1,
        yMax: 5,
        lockAspectRatio: true,
      ),
      grid: grid,
      scale: scale,
    );
    final ctx = PlotRenderContext(config, const PanZoom(), size);
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    GridRenderer.drawGrid(canvas, ctx);
    final image = await recorder.endRecording().toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    addTearDown(image.dispose);
    final data = await image.toByteData(format: ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    var ink = 0;
    for (var i = 0; i < bytes.length; i += 4) {
      if (bytes[i] < 200) ink++;
    }
    return ink;
  }

  group('GridRenderer part dispatch', () {
    test('cartesian, polar, dots and isometric still paint', () async {
      for (final grid in [
        const CartesianGrid(color: Color(0xFF000000)),
        const PolarGrid(color: Color(0xFF000000)),
        const DotGrid(color: Color(0xFF000000)),
        const IsometricGrid(color: Color(0xFF000000)),
      ]) {
        expect(
          await inkPixels(grid),
          greaterThan(0),
          reason: '${grid.runtimeType} must paint after the part split',
        );
      }
    });

    test('log cartesian routing stays in the shared library', () async {
      expect(
        await inkPixels(
          const CartesianGrid(color: Color(0xFF000000)),
          scale: ScaleSpec.logY,
        ),
        greaterThan(0),
        reason: 'log cartesian grid must still paint',
      );
    });
  });
}
