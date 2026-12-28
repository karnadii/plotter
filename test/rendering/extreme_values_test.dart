// Guards for the text and number-line renderers:
//  - finite-but-huge bounds that overflow mapX still produce a visible line;
//  - non-finite opacity never degrades to a fully opaque draw;
//  - multi-line TextAlign survives the switch to LabelLayoutCache.
//
// Plain `test(...)` (not `testWidgets`) — the renderers are driven directly
// through a PictureRecorder, with no widget tree to pump.

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/label_layout_cache.dart';
import 'package:plotter/src/rendering/series_renderers/number_line_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/text_series_renderer.dart';

const _size = Size(400, 300);

ResolvedConfig _config() => ResolvedConfig(
  viewport: const ViewportSpec(xMin: -1, xMax: 11, yMin: -5, yMax: 5),
);

Future<ui.Image> _draw(void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(
    _size.width.toInt(),
    _size.height.toInt(),
  );
  addTearDown(image.dispose);
  return image;
}

Future<int> _nonTransparentPixelCount(ui.Image image) async {
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  var count = 0;
  for (var i = 3; i < bytes.length; i += 4) {
    if (bytes[i] != 0) count++;
  }
  return count;
}

Future<int> _textPixelCount({SeriesStyle? style}) async {
  final config = _config();
  final series = TextSeries(
    text: 'VISIBLE',
    position: PlotPoint('5', '0'),
    fontSize: 32,
    style: style,
  );
  final image = await _draw((canvas) {
    const TextSeriesRenderer().render(
      canvas,
      PlotRenderContext(config, const PanZoom(), _size),
      SampledTextSeries(series, x: 5, y: 0),
      Colors.black,
    );
  });
  return _nonTransparentPixelCount(image);
}

Future<int> _numberLinePixelCount(SeriesStyle style) async {
  final config = _config();
  final series = NumberLineSeries.fromBounds(
    min: 0,
    max: 10,
    minInclusive: true,
    maxInclusive: true,
    style: style,
  );
  final image = await _draw((canvas) {
    NumberLineSeriesRenderer().render(
      canvas,
      PlotRenderContext(config, const PanZoom(), _size),
      SampledNumberLineSeries(
        series,
        min: 0,
        max: 10,
        minInclusive: true,
        maxInclusive: true,
        yLevel: 0,
      ),
      Colors.black,
    );
  });
  return _nonTransparentPixelCount(image);
}

void main() {
  group('extreme number-line bounds', () {
    test('huge finite bounds overflow to a viewport-filling clipped line', () {
      final interval = numberLineVisibleInterval(
        min: -1e308,
        max: 1e308,
        dataLeft: 0,
        dataRight: 100,
        // Both products overflow to -Infinity / +Infinity.
        mapX: (value) => value * 1e308,
      );

      expect(interval, isNotNull);
      expect(interval!.startX, 0.0);
      expect(interval.endX, 100.0);
    });

    test('one overflowing bound keeps the finite end', () {
      final interval = numberLineVisibleInterval(
        min: -1e308,
        max: 20,
        dataLeft: 0,
        dataRight: 100,
        mapX: (value) => value < 0 ? double.negativeInfinity : value,
      );

      expect(interval, isNotNull);
      expect(interval!.startX, 0.0);
      expect(interval.endX, 20.0);
    });

    test('bounds overflowing to the same side never fill the viewport', () {
      final interval = numberLineVisibleInterval(
        min: 1e308,
        max: 1.7e308,
        dataLeft: 0,
        dataRight: 100,
        // Both products overflow to +Infinity (interval is off-screen).
        mapX: (value) => value * 10,
      );

      expect(interval, isNotNull);
      expect(interval!.startX, 100.0);
      expect(interval.endX, 100.0);
    });

    test('degenerate mappings still return null', () {
      expect(
        numberLineVisibleInterval(
          min: 0,
          max: 1,
          dataLeft: 0,
          dataRight: 100,
          mapX: (_) => double.nan,
        ),
        isNull,
      );
      expect(
        numberLineVisibleInterval(
          min: 5,
          max: -5,
          dataLeft: 0,
          dataRight: 100,
          mapX: (value) => value,
        ),
        isNull,
      );
    });
  });

  group('non-finite opacity never draws opaque', () {
    test('text renderer skips a NaN-opacity label', () async {
      final drawn = await _textPixelCount(
        style: const SeriesStyle(opacity: double.nan),
      );
      expect(drawn, 0);
      expect(await _textPixelCount(), greaterThan(0));
    });

    test('number-line renderer skips a NaN-opacity line', () async {
      final drawn = await _numberLinePixelCount(
        const SeriesStyle(opacity: double.nan),
      );
      expect(drawn, 0);
      expect(await _numberLinePixelCount(const SeriesStyle()), greaterThan(0));
    });
  });

  group('number-line stroke geometry', () {
    test('dashPattern reduces the stroked line coverage', () async {
      final solid = await _numberLinePixelCount(
        const SeriesStyle(lineWidth: 4),
      );
      final dashed = await _numberLinePixelCount(
        const SeriesStyle(lineWidth: 4, dashPattern: [8.0, 8.0]),
      );

      expect(solid, greaterThan(0));
      expect(dashed, greaterThan(0));
      expect(dashed, lessThan(solid));
    });
  });

  group('LabelLayoutCache text alignment', () {
    test('TextAlign is part of the key and reaches the painter', () {
      final cache = LabelLayoutCache();
      const style = TextStyle(fontSize: 14);
      const text = 'short\nlonger line';

      final left = cache.acquire(text, style, textAlign: TextAlign.left);
      final right = cache.acquire(text, style, textAlign: TextAlign.right);

      expect(left.textAlign, TextAlign.left);
      expect(right.textAlign, TextAlign.right);
      expect(identical(left, right), isFalse);
      expect(
        identical(
          right,
          cache.acquire(text, style, textAlign: TextAlign.right),
        ),
        isTrue,
      );
      // Default callers (axis labels) keep the previous start alignment and
      // a single shared entry.
      final start = cache.acquire(text, style);
      expect(start.textAlign, TextAlign.start);
      expect(identical(start, cache.acquire(text, style)), isTrue);
    });

    test('multi-line text still renders through the cached path', () async {
      final config = _config();
      final series = TextSeries(
        text: 'short\nlonger line',
        position: PlotPoint('5', '0'),
        fontSize: 24,
        textAlign: TextAlign.right,
      );
      final image = await _draw((canvas) {
        const TextSeriesRenderer().render(
          canvas,
          PlotRenderContext(config, const PanZoom(), _size),
          SampledTextSeries(series, x: 5, y: 0),
          Colors.black,
        );
      });

      expect(await _nonTransparentPixelCount(image), greaterThan(0));
    });
  });
}
