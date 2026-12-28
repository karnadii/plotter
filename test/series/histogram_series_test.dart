import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/histogram_series_renderer.dart';

/// The histogram contract is lenient draw-whatever — the
/// renderer paints every finite bin as given (negative heights extend
/// below the baseline, overlapping/unsorted bins overdraw in order)
/// and only skips non-finite bins. Strictness lives at the
/// construction boundary (`HistogramSeries` throws on non-finite or
/// inverted bins); the renderer itself never throws on data.
/// Product call: leniency wins — a malformed bin degrades to a
/// visible bar, not a blank frame.
Future<Uint8List> _pixels(
  HistogramSeries series,
  ResolvedConfig config, {
  int width = 400,
  int height = 400,
}) async {
  final size = Size(width.toDouble(), height.toDouble());
  final ctx = PlotRenderContext(config, const PanZoom(), size);
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF));
  HistogramSeriesRenderer().render(
    canvas,
    ctx,
    SampledHistogramSeries(series, series.bins),
    const Color(0xFF0000FF),
  );
  final image = await recorder.endRecording().toImage(width, height);
  addTearDown(image.dispose);
  return (await image.toByteData(format: ImageByteFormat.rawRgba))!.buffer
      .asUint8List();
}

int _at(Uint8List bytes, int width, int x, int y) {
  final o = (y * width + x) * 4;
  return (bytes[o + 3] << 24) |
      (bytes[o] << 16) |
      (bytes[o + 1] << 8) |
      bytes[o + 2];
}

ResolvedConfig _config() => ResolvedConfig().copyWith(
  viewport: const vp.ViewportSpec(
    xMin: -1,
    xMax: 4,
    yMin: -4,
    yMax: 4,
    lockAspectRatio: false,
  ),
);

PlotRenderContext _ctx(ResolvedConfig config) =>
    PlotRenderContext(config, const PanZoom(), const Size(400, 400));

void main() {
  group('histogram lenient contract', () {
    test('negative height extends below the baseline', () async {
      final config = _config();
      final series = HistogramSeries(
        bins: [HistogramItem.checked(min: 0, max: 1, height: -2)],
      );
      final bytes = await _pixels(series, config);
      final ctx = _ctx(config);
      final cx = ctx.mapX(0.5).round();
      final aboveBaseline = ctx.mapYForAxis(1.0, YAxisSide.left).round();
      final belowBaseline = ctx.mapYForAxis(-1.0, YAxisSide.left).round();
      // Fill is blue at 0.4 opacity over white: blue channel stays
      // full, red/green drop.
      int blue(int x, int y) => _at(bytes, 400, x, y) & 0xFF;
      expect(blue(cx, belowBaseline), 0xFF);
      expect(
        blue(cx, aboveBaseline),
        0xFF,
        reason: 'above the baseline stays background white',
      );
      int red(int x, int y) => (_at(bytes, 400, x, y) >> 16) & 0xFF;
      expect(
        red(cx, belowBaseline),
        lessThan(0xFF),
        reason: 'negative bar must paint below the baseline',
      );
      expect(red(cx, aboveBaseline), 0xFF);
    });

    test('overlapping and unsorted bins all paint in order', () async {
      final config = _config();
      final series = HistogramSeries(
        bins: [
          HistogramItem.checked(min: 2, max: 3, height: 1),
          HistogramItem.checked(min: 0, max: 1, height: 2),
          HistogramItem.checked(min: 0.5, max: 1.5, height: 3),
        ],
      );
      final bytes = await _pixels(series, config);
      final ctx = _ctx(config);
      int red(double mathX, double mathY) {
        final x = ctx.mapX(mathX).round();
        final y = ctx.mapYForAxis(mathY, YAxisSide.left).round();
        return (_at(bytes, 400, x, y) >> 16) & 0xFF;
      }

      // Region covered only by the first (unsorted) bin.
      expect(red(2.5, 0.5), lessThan(0xFF));
      // Region covered only by the second bin.
      expect(red(0.25, 1.5), lessThan(0xFF));
      // Overlap of second + third: painted (later overdraws earlier).
      expect(red(1.0, 2.5), lessThan(0xFF));
    });

    test('construction boundary still rejects non-finite/inverted', () {
      expect(
        () => HistogramSeries(
          bins: [HistogramItem.checked(min: 1, max: 0, height: 1)],
        ),
        throwsArgumentError,
      );
      expect(
        () => HistogramSeries(
          bins: [HistogramItem.checked(min: 0, max: 1, height: double.nan)],
        ),
        throwsArgumentError,
      );
    });
  });
}
