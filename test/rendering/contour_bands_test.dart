import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/box_plot_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/contour_series_renderer.dart';

/// Contour-band and box-outlier radius guards (renderer-only).
///
/// Contour band fills must use the cell-center average of the four
/// corners, not the single bottom-left corner value.
/// Boxplot outlier markers must honor `SeriesStyle.pointRadius`
/// instead of a hardcoded 3.0 (hollow rings stay the convention; only
/// the radius becomes style-driven). Outliers paint with the stroke
/// paint, so assertions sample on-ring pixels, not interiors.
/// Ring strokes anti-alias at fractional centers: red dominance (full
/// red + alpha, dim green/blue) rather than exact equality.
bool _isRed(int argb) =>
    ((argb >> 24) & 0xFF) == 0xFF &&
    ((argb >> 16) & 0xFF) == 0xFF &&
    ((argb >> 8) & 0xFF) < 0x80 &&
    (argb & 0xFF) < 0x80;

/// Captured pixels of a rendered frame for synchronous assertions.
class _Shot {
  _Shot(this.width, this.bytes);

  final int width;
  final Uint8List bytes;

  int at(int x, int y) {
    final offset = (y * width + x) * 4;
    return (bytes[offset + 3] << 24) |
        (bytes[offset] << 16) |
        (bytes[offset + 1] << 8) |
        bytes[offset + 2];
  }

  /// First red-dominant row in the vertical run, if any. Robust to ±1px
  /// rounding of stroked rings at fractional centers.
  int? findRedY(int x, int yTop, int yBottom) {
    for (var y = yTop; y <= yBottom; y++) {
      if (_isRed(at(x, y))) return y;
    }
    return null;
  }
}

Future<_Shot> _capture(Future<Image> rendered) async {
  final image = await rendered;
  addTearDown(image.dispose);
  final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  return _Shot(image.width, bytes);
}

Future<Image> _render(
  SeriesRenderer renderer,
  SampledSeries sampled,
  ResolvedConfig config,
  Color color,
) async {
  const size = Size(400, 400);
  final ctx = PlotRenderContext(config, const PanZoom(), size);
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF));
  renderer.render(canvas, ctx, sampled, color);
  return recorder.endRecording().toImage(400, 400);
}

PlotRenderContext _ctxFor(ResolvedConfig config) =>
    PlotRenderContext(config, const PanZoom(), const Size(400, 400));

void main() {
  group('contour band centering', () {
    test('fill bands by cell-center average, not one corner', () async {
      const red = Color(0xFFFF0000);
      const blue = Color(0xFF0000FF);
      final series = ContourSeries(
        expression: 'z',
        levels: const [5.0],
        levelColors: const [red, blue],
        filled: true,
        fillOpacity: 1.0,
      );
      // One cell; hot bottom-left corner only. One-corner banding reads
      // 6 → band 1 (blue); center average is 1.5 → band 0 (red). The
      // z=5 isoline hugs the hot corner (~17% along each edge), far
      // from the cell center, so the center pixel is pure fill.
      final sampled = SampledContourSeries(
        series,
        SampledGrid(
          Float64List.fromList(const [6.0, 0.0, 0.0, 0.0]),
          columns: 2,
          rows: 2,
          x: const AxisSpan(0, 2),
          y: const AxisSpan(0, 2),
        ),
        levels: const [5.0],
      );
      final config = ResolvedConfig().copyWith(
        viewport: const vp.ViewportSpec(
          xMin: 0,
          xMax: 2,
          yMin: 0,
          yMax: 2,
          lockAspectRatio: false,
        ),
      );
      final shot = await _capture(
        _render(
          ContourSeriesRenderer(),
          sampled,
          config,
          const Color(0xFF000000),
        ),
      );
      final ctx = _ctxFor(config);
      final cx = ctx.mapX(0.5).round();
      final cy = ctx.mapYForAxis(0.5, YAxisSide.left).round();
      expect(
        shot.at(cx, cy),
        0xFFFF0000,
        reason: 'cell average 1.5 < 5 must fill band 0 (red)',
      );
    });
  });

  group('boxplot outlier radius', () {
    const box = BoxPlotItem(
      position: 0,
      min: 0,
      q1: 1,
      median: 2,
      q3: 3,
      max: 4,
      outliers: [6.0],
    );

    ResolvedConfig config() => ResolvedConfig().copyWith(
      viewport: const vp.ViewportSpec(
        xMin: -2,
        xMax: 2,
        yMin: -1,
        yMax: 8,
        lockAspectRatio: false,
      ),
    );

    test('outlier honors style pointRadius', () async {
      final series = BoxPlotSeries(
        boxes: const [box],
        style: const SeriesStyle(pointRadius: 8.0),
      );
      final cfg = config();
      final shot = await _capture(
        _render(
          BoxPlotSeriesRenderer(),
          SampledBoxPlotSeries(series, const [box]),
          cfg,
          const Color(0xFFFF0000),
        ),
      );
      final ctx = _ctxFor(cfg);
      final cx = ctx.mapX(0).round();
      final cy = ctx.mapYForAxis(6.0, YAxisSide.left).round();
      // Ring must exist out at r=8 (nothing painted there pre-fix).
      expect(
        shot.findRedY(cx, cy + 6, cy + 10),
        isNotNull,
        reason: 'pointRadius 8 must paint a ring out at r=8',
      );
      // Hollow interior stays background (rings, not discs).
      expect(shot.at(cx, cy), 0xFFFFFFFF);
    });

    test('outlier defaults to radius 3 without style', () async {
      final series = BoxPlotSeries(boxes: const [box]);
      final cfg = config();
      final shot = await _capture(
        _render(
          BoxPlotSeriesRenderer(),
          SampledBoxPlotSeries(series, const [box]),
          cfg,
          const Color(0xFFFF0000),
        ),
      );
      final ctx = _ctxFor(cfg);
      final cx = ctx.mapX(0).round();
      final cy = ctx.mapYForAxis(6.0, YAxisSide.left).round();
      expect(
        shot.findRedY(cx, cy + 1, cy + 5),
        isNotNull,
        reason: 'default radius-3 ring must paint near r=3',
      );
      expect(
        shot.findRedY(cx, cy + 6, cy + 10),
        isNull,
        reason: 'default radius 3 must not paint out at r=8',
      );
    });
  });
}
