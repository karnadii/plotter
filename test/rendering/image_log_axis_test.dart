// Regression coverage for image drawing on logarithmic axes.
//
// Before the four-corner extent guard, an ImageSeries with a positive
// center but a non-positive edge (e.g. x: 1, width: 4) mapped that edge
// to the -230 log sentinel. The edge-difference pixel extent then became
// ~57 000 px and the image covered the whole plot. These tests render a
// REAL ui.Image through the renderer and inspect the painted pixels, so
// they fail on the stretched geometry rather than just asserting no throw.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/image_series_renderer.dart';

const _size = Size(500, 400);

ResolvedConfig _logXConfig() => ResolvedConfig(
  viewport: const vp.ViewportSpec(
    xMin: 0.1,
    xMax: 10,
    yMin: -5,
    yMax: 5,
    lockAspectRatio: false,
  ),
  scale: const ScaleSpec(xScale: ScaleType.logarithmic),
);

Future<ui.Image> _solidImage(int width, int height, Color color) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = color,
  );
  return recorder.endRecording().toImage(width, height);
}

Future<ui.Image> _render(ImageSeries series, {ResolvedConfig? config}) async {
  final cfg = config ?? _logXConfig();
  const viewport = PanZoom();
  final ctx = PlotRenderContext(cfg, viewport, _size);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  ImageSeriesRenderer().render(
    canvas,
    ctx,
    SampledImageSeries(series, center: series.center.literalOffset!),
    Colors.red,
  );
  return recorder.endRecording().toImage(
    _size.width.toInt(),
    _size.height.toInt(),
  );
}

/// Bounding box / coverage of every non-transparent painted pixel.
Future<({int minX, int maxX, int minY, int maxY, int count, int maxAlpha})>
_paintedPixels(ui.Image image) async {
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  var minX = image.width;
  var minY = image.height;
  var maxX = -1;
  var maxY = -1;
  var count = 0;
  var maxAlpha = 0;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final alpha = bytes[(y * image.width + x) * 4 + 3];
      if (alpha > 0) {
        count++;
        if (alpha > maxAlpha) maxAlpha = alpha;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  return (
    minX: minX,
    maxX: maxX,
    minY: minY,
    maxY: maxY,
    count: count,
    maxAlpha: maxAlpha,
  );
}

void main() {
  group('ImageSeries on a log X axis', () {
    test('a non-positive edge hits the sentinel (reproduction)', () {
      final ctx = PlotRenderContext(_logXConfig(), const PanZoom(), _size);
      // x = 1 is in range, but x - width / 2 = -1 is not: mapX parks it
      // far outside dataRect, which is what used to blow up the extent.
      expect(ctx.mapX(-1), lessThan(ctx.dataRect.left - _size.width));
      expect(ctx.mapX(1), greaterThan(ctx.dataRect.left));
    });

    test('an extent crossing zero is skipped, not stretched', () async {
      final image = await _solidImage(1, 1, Colors.red);
      addTearDown(image.dispose);
      final out = await _render(
        ImageSeries(
          center: PlotPoint.at(1, 0),
          width: 4,
          height: 2,
          image: image,
        ),
      );
      addTearDown(out.dispose);
      final painted = await _paintedPixels(out);
      expect(
        painted.count,
        0,
        reason: 'the crossing image must not paint a 57 000 px band',
      );
    });

    test('a fully positive extent paints inside dataRect', () async {
      final image = await _solidImage(1, 1, Colors.red);
      addTearDown(image.dispose);
      final out = await _render(
        ImageSeries(
          center: PlotPoint.at(2, 0),
          width: 2,
          height: 1,
          image: image,
        ),
      );
      addTearDown(out.dispose);
      final painted = await _paintedPixels(out);
      expect(painted.count, greaterThan(0));
      expect(painted.minX, greaterThanOrEqualTo(0));
      expect(painted.maxX, lessThan(_size.width.toInt()));
      expect(painted.minY, greaterThanOrEqualTo(0));
      expect(painted.maxY, lessThan(_size.height.toInt()));
      expect(
        painted.maxX - painted.minX,
        lessThan(_size.width.toInt()),
        reason: 'the painted width must stay within the plot',
      );
    });

    test('opacity composes series.opacity with style.opacity', () async {
      final image = await _solidImage(2, 1, Colors.red);
      addTearDown(image.dispose);
      final series = ImageSeries(
        center: PlotPoint.at(3, 0),
        width: 2,
        height: 0.5,
      );
      final opaque = await _render(
        ImageSeries(
          center: series.center,
          width: series.width,
          height: series.height,
          image: image,
        ),
      );
      addTearDown(opaque.dispose);
      final dimmed = await _render(
        ImageSeries(
          center: series.center,
          width: series.width,
          height: series.height,
          image: image,
          opacity: 0.5,
          style: const SeriesStyle(opacity: 0.5),
        ),
      );
      addTearDown(dimmed.dispose);
      final opaqueAlpha = (await _paintedPixels(opaque)).maxAlpha;
      final dimmedAlpha = (await _paintedPixels(dimmed)).maxAlpha;
      expect(opaqueAlpha, greaterThan(240));
      expect(dimmedAlpha, greaterThan(40));
      expect(dimmedAlpha, lessThan(100));
    });

    test(
      'rotation composes with the mapped extent and stays in dataRect',
      () async {
        final image = await _solidImage(2, 1, Colors.red);
        addTearDown(image.dispose);
        ImageSeries at(double rotation) => ImageSeries(
          center: PlotPoint.at(3, 0),
          width: 2,
          height: 0.5,
          image: image,
          rotation: rotation,
        );
        final straight = await _render(at(0));
        addTearDown(straight.dispose);
        final rotated = await _render(at(math.pi / 2));
        addTearDown(rotated.dispose);
        final flat = await _paintedPixels(straight);
        final turned = await _paintedPixels(rotated);
        // A 90-degree turn swaps the painted width/height: the ~75 px wide
        // unrotated image becomes ~75 px tall.
        expect(flat.maxY - flat.minY, lessThan(30));
        expect(turned.maxY - turned.minY, greaterThan(60));
        expect(turned.minX, greaterThanOrEqualTo(0));
        expect(turned.maxX, lessThan(_size.width.toInt()));
        expect(turned.minY, greaterThanOrEqualTo(0));
        expect(turned.maxY, lessThan(_size.height.toInt()));
      },
    );
  });

  test('copyWith carries id through', () {
    final series = ImageSeries(
      center: PlotPoint.at(1, 1),
      width: 2,
      height: 2,
      id: 'img-1',
    );
    expect(series.copyWith(center: PlotPoint.at(2, 1)).id, 'img-1');
  });
}
