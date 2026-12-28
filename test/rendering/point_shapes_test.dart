import 'dart:typed_data';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/series_renderers/data_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/point_series_renderer.dart';

/// Paints [renderer] into a fresh [PictureRecorder] and returns the
/// resulting RGBA byte buffer along with image dimensions. Caller
/// owns disposal of the image.
Future<({Uint8List bytes, int width, int height})> _render({
  required SeriesRenderer renderer,
  required SampledSeries sampled,
  required ResolvedConfig config,
  Size size = const Size(200, 200),
  Color background = const Color(0xFF000000),
  Color assignedColor = Colors.white,
}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = background);
  renderer.render(
    canvas,
    PlotRenderContext(config, const PanZoom(), size),
    sampled,
    assignedColor,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  addTearDown(image.dispose);
  final byteData = await image.toByteData(format: ImageByteFormat.rawRgba);
  return (
    bytes: byteData!.buffer.asUint8List(),
    width: size.width.toInt(),
    height: size.height.toInt(),
  );
}

int _coloredPixelCount(Uint8List bytes, int width, int height) {
  // Background is opaque black (R=G=B=0). Anything with R>0 is part
  // of the rendered series in white.
  var count = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    if (bytes[i] > 0) count++;
  }
  return count;
}

int _coloredAt(Uint8List bytes, int width, int x, int y) {
  final offset = (y * width + x) * 4;
  return bytes[offset]; // red channel of white-on-black image
}

({int red, int green, int blue, int alpha}) _rgbaAt(
  Uint8List bytes,
  int width,
  int x,
  int y,
) {
  final offset = (y * width + x) * 4;
  return (
    red: bytes[offset],
    green: bytes[offset + 1],
    blue: bytes[offset + 2],
    alpha: bytes[offset + 3],
  );
}

void main() {
  // A 4-point scatter dataset spanning the visible canvas.
  final data = const [
    Offset(-8, -4),
    Offset(-2, 4),
    Offset(2, -4),
    Offset(8, 4),
  ];

  ResolvedConfig config() => ResolvedConfig(
    theme: PlotTheme.light(),
    viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -5, yMax: 5),
  );

  group('DataSeriesRenderer', () {
    test('renders circle markers when no pointShape is set', () async {
      final series = DataSeries(data: data, showPoints: true, showLines: false);
      final sampled = SampledDataSeries(series, data);
      final out = await _render(
        renderer: DataSeriesRenderer(),
        sampled: sampled,
        config: config(),
      );
      expect(
        _coloredPixelCount(out.bytes, out.width, out.height),
        greaterThan(0),
      );
    });

    test('renders all PointShape variants', () async {
      for (final shape in PointShape.values) {
        final series = DataSeries(
          data: data,
          showPoints: true,
          showLines: false,
          style: SeriesStyle(pointShape: shape, pointRadius: 5),
        );
        final sampled = SampledDataSeries(series, data);
        final out = await _render(
          renderer: DataSeriesRenderer(),
          sampled: sampled,
          config: config(),
        );
        expect(
          _coloredPixelCount(out.bytes, out.width, out.height),
          greaterThan(0),
          reason: 'shape $shape produced no pixels',
        );
      }
    });

    test('honors pointRadius override', () async {
      final small = DataSeries(
        data: data,
        showPoints: true,
        showLines: false,
        style: const SeriesStyle(pointShape: PointShape.circle, pointRadius: 2),
      );
      final large = DataSeries(
        data: data,
        showPoints: true,
        showLines: false,
        style: const SeriesStyle(pointShape: PointShape.circle, pointRadius: 8),
      );
      final smallOut = await _render(
        renderer: DataSeriesRenderer(),
        sampled: SampledDataSeries(small, data),
        config: config(),
      );
      final largeOut = await _render(
        renderer: DataSeriesRenderer(),
        sampled: SampledDataSeries(large, data),
        config: config(),
      );
      expect(
        _coloredPixelCount(largeOut.bytes, largeOut.width, largeOut.height),
        greaterThan(
          _coloredPixelCount(smallOut.bytes, smallOut.width, smallOut.height),
        ),
        reason: 'larger pointRadius should cover more pixels',
      );
    });

    test('connecting line draws between points when showLines=true', () async {
      final series = DataSeries(data: data, showPoints: false, showLines: true);
      final sampled = SampledDataSeries(series, data);
      final out = await _render(
        renderer: DataSeriesRenderer(),
        sampled: sampled,
        config: config(),
      );
      // Midpoint between data[0] and data[1] in math coords:
      //   x = (-8 + -2)/2 = -5 → canvas x ≈ 50 of 200
      //   y = (-4 + 4)/2  =  0 → canvas y ≈ 100 of 200
      expect(_coloredAt(out.bytes, out.width, 50, 100), greaterThan(0));
    });

    test(
      'no connecting line when showLines=false — midpoint stays background',
      () async {
        final series = DataSeries(
          data: data,
          showPoints: false,
          showLines: false,
        );
        final sampled = SampledDataSeries(series, data);
        final out = await _render(
          renderer: DataSeriesRenderer(),
          sampled: sampled,
          config: config(),
        );
        // Same midpoint as above. With showLines=false, this pixel
        // should be background (R=0).
        expect(_coloredAt(out.bytes, out.width, 50, 100), equals(0));
      },
    );

    test('connect-and-marker: both line and markers draw', () async {
      final series = DataSeries(data: data, showPoints: true, showLines: true);
      final sampled = SampledDataSeries(series, data);
      final out = await _render(
        renderer: DataSeriesRenderer(),
        sampled: sampled,
        config: config(),
      );
      // Midpoint of segment (line) AND marker location at data[0]
      //   data[0] = (-8, -4) → canvas (20, 140)
      //   segment midpoint between 0 and 1 = canvas (50, 100)
      expect(_coloredAt(out.bytes, out.width, 20, 140), greaterThan(0));
      expect(_coloredAt(out.bytes, out.width, 50, 100), greaterThan(0));
    });

    test(
      'closed draws the final segment without filling the polygon',
      () async {
        const triangle = [Offset(-4, -4), Offset(4, -4), Offset(4, 4)];
        final series = DataSeries(
          data: triangle,
          showPoints: false,
          showLines: true,
          closed: true,
        );

        final out = await _render(
          renderer: DataSeriesRenderer(),
          sampled: SampledDataSeries(series, triangle),
          config: config(),
        );

        expect(_coloredAt(out.bytes, out.width, 100, 100), greaterThan(0));
      },
    );

    test('honors independent fill color and opacity', () async {
      const square = [
        Offset(-5, -2),
        Offset(5, -2),
        Offset(5, 2),
        Offset(-5, 2),
      ];
      final series = DataSeries(
        data: square,
        showPoints: false,
        showLines: true,
        filled: true,
        // The fill no longer closes the stroked outline; ask for a closed
        // outline explicitly so the boundary probe still sees the red stroke.
        closed: true,
        lineWidth: 4,
        style: const SeriesStyle(fillColor: Colors.blue, fillOpacity: 1),
      );

      final out = await _render(
        renderer: DataSeriesRenderer(),
        sampled: SampledDataSeries(series, square),
        config: config(),
        assignedColor: Colors.red,
      );

      final center = _rgbaAt(out.bytes, out.width, 100, 100);
      final outline = _rgbaAt(out.bytes, out.width, 50, 100);
      expect(center.blue, greaterThan(center.red));
      expect(outline.red, greaterThan(outline.blue));
    });

    test('honors dashPattern for connected data', () async {
      const line = [Offset(-8, 0), Offset(8, 0)];
      final solid = DataSeries(
        data: line,
        showPoints: false,
        showLines: true,
        lineWidth: 4,
      );
      final dashed = DataSeries(
        data: line,
        showPoints: false,
        showLines: true,
        lineWidth: 4,
        dashPattern: const [4, 4],
      );

      final solidOut = await _render(
        renderer: DataSeriesRenderer(),
        sampled: SampledDataSeries(solid, line),
        config: config(),
      );
      final dashedOut = await _render(
        renderer: DataSeriesRenderer(),
        sampled: SampledDataSeries(dashed, line),
        config: config(),
      );

      expect(
        _coloredPixelCount(dashedOut.bytes, dashedOut.width, dashedOut.height),
        lessThan(
          _coloredPixelCount(solidOut.bytes, solidOut.width, solidOut.height),
        ),
      );
    });
  });

  group('PointSeriesRenderer', () {
    test('renders single point with default circle', () async {
      final series = PointSeries(position: PlotPoint('1', '1'));
      final sampled = SampledPointSeries(series, 1.0, 1.0);
      final out = await _render(
        renderer: PointSeriesRenderer(),
        sampled: sampled,
        config: config(),
      );
      expect(
        _coloredPixelCount(out.bytes, out.width, out.height),
        greaterThan(0),
      );
    });

    test('honors pointShape and pointRadius', () async {
      final series = PointSeries(
        position: PlotPoint('0', '0'),
        style: const SeriesStyle(
          pointShape: PointShape.triangle,
          pointRadius: 10,
        ),
      );
      final sampled = SampledPointSeries(series, 0.0, 0.0);
      final out = await _render(
        renderer: PointSeriesRenderer(),
        sampled: sampled,
        config: config(),
      );
      expect(
        _coloredPixelCount(out.bytes, out.width, out.height),
        greaterThan(0),
      );
    });
  });
}
