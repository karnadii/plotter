// Style + numeric-safety contracts for the field/aggregate renderers.
//
// The dash tests render each subtype twice (solid vs dashed) and compare
// the number of full-strength stroke pixels. dashPath() emits gaps, so a
// dashed outline must paint measurably fewer stroke pixels than a solid
// one — this catches renderers that silently ignore style.dashPattern.
//
// The log-axis tests pin the math-space sentinel gate: non-positive
// values must be skipped rather than mapped to the -230 log sentinel
// and streaked to the canvas edge.

import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/bar_chart_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/box_plot_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/histogram_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/slope_field_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/vector_field_series_renderer.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

ResolvedConfig _config({
  ScaleSpec scale = const ScaleSpec(),
  double xMin = -5,
  double xMax = 5,
  double yMin = -5,
  double yMax = 5,
}) {
  return ResolvedConfig().copyWith(
    viewport: vp.ViewportSpec(
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
      lockAspectRatio: false,
    ),
    scale: scale,
  );
}

PlotRenderContext _ctx(ResolvedConfig config, Size size) =>
    PlotRenderContext(config, const PanZoom(), size);

Future<Uint8List> _pixels(Size size, void Function(Canvas canvas) paint) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF));
  paint(canvas);
  final image = await recorder.endRecording().toImage(
    size.width.toInt(),
    size.height.toInt(),
  );
  addTearDown(image.dispose);
  return (await image.toByteData(format: ImageByteFormat.rawRgba))!.buffer
      .asUint8List();
}

/// Counts opaque, fully saturated red pixels — only the stroke paints
/// this color (the translucent fill blends toward white).
int _strokePixels(Uint8List px, Size size) {
  final width = size.width.toInt();
  var count = 0;
  for (var y = 0; y < size.height; y++) {
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      if (px[i] >= 250 && px[i + 1] <= 40 && px[i + 2] <= 40) count++;
    }
  }
  return count;
}

Future<(int solid, int dashed)> _dashCounts(
  Size size,
  List<double> pattern,
  void Function(Canvas canvas, List<double>? dashPattern) paint,
) async {
  final solid = await _pixels(size, (canvas) => paint(canvas, null));
  final dashed = await _pixels(size, (canvas) => paint(canvas, pattern));
  return (_strokePixels(solid, size), _strokePixels(dashed, size));
}

void main() {
  group('dashPattern reaches aggregate/field outlines', () {
    const size = Size(400, 400);
    const pattern = [6.0, 10.0];

    test('box plot outline, whiskers and median', () async {
      final config = _config();
      final ctx = _ctx(config, size);
      final counts = await _dashCounts(size, pattern, (canvas, dash) {
        final series = BoxPlotSeries(
          boxes: [
            BoxPlotItem(position: 0, min: -2, q1: -1, median: 0, q3: 1, max: 2),
          ],
          boxWidth: 0.8,
          dashPattern: dash,
        );
        BoxPlotSeriesRenderer().render(
          canvas,
          ctx,
          SampledBoxPlotSeries(series, series.boxes),
          _red,
        );
      });
      expect(counts.$1, greaterThan(50));
      expect(counts.$2, lessThan(counts.$1 * 0.8));
    });

    test('bar chart outline', () async {
      final config = _config();
      final ctx = _ctx(config, size);
      final counts = await _dashCounts(size, pattern, (canvas, dash) {
        final series = BarChartSeries(
          bars: [BarChartItem(position: 1, length: 3)],
          barWidth: 0.8,
          dashPattern: dash,
        );
        BarChartSeriesRenderer().render(
          canvas,
          ctx,
          SampledBarChartSeries(series, series.bars),
          _red,
        );
      });
      expect(counts.$1, greaterThan(50));
      expect(counts.$2, lessThan(counts.$1 * 0.8));
    });

    test('histogram bin outline', () async {
      final config = _config();
      final ctx = _ctx(config, size);
      final counts = await _dashCounts(size, pattern, (canvas, dash) {
        final series = HistogramSeries(
          bins: [HistogramItem.checked(min: -1, max: 2, height: 3)],
          dashPattern: dash,
        );
        HistogramSeriesRenderer().render(
          canvas,
          ctx,
          SampledHistogramSeries(series, series.bins),
          _red,
        );
      });
      expect(counts.$1, greaterThan(50));
      expect(counts.$2, lessThan(counts.$1 * 0.8));
    });

    test('slope field trajectory', () async {
      final config = _config();
      final ctx = _ctx(config, size);
      final trajectory = SampledCurve(
        [
          const SampledPoint(x: -4, y: 0, valid: true),
          const SampledPoint(x: 4, y: 0, valid: true),
        ],
        const [0],
      );
      final counts = await _dashCounts(size, pattern, (canvas, dash) {
        final series = SlopeFieldSeries(
          expression: 'y',
          resolution: 5,
          trajectoryColor: _red,
          dashPattern: dash,
        );
        SlopeFieldSeriesRenderer().render(
          canvas,
          ctx,
          SampledSlopeFieldSeries(series, const [], [trajectory]),
          _blue,
        );
      });
      expect(counts.$1, greaterThan(50));
      expect(counts.$2, lessThan(counts.$1 * 0.8));
    });

    test('vector field arrows', () async {
      final config = _config();
      final ctx = _ctx(config, size);
      final samples = <VectorFieldSample>[];
      for (var x = -4.0; x <= 4; x += 2) {
        for (var y = -4.0; y <= 4; y += 2) {
          samples.add(VectorFieldSample(x, y, 1, 0, 1));
        }
      }
      final counts = await _dashCounts(size, const [3.0, 6.0], (canvas, dash) {
        final series = VectorFieldSeries(
          dxExpression: '1',
          dyExpression: '0',
          resolution: 5,
          dashPattern: dash,
        );
        VectorFieldSeriesRenderer().render(
          canvas,
          ctx,
          SampledVectorFieldSeries(series, samples),
          _red,
        );
      });
      expect(counts.$1, greaterThan(50));
      expect(counts.$2, lessThan(counts.$1 * 0.8));
    });
  });

  group('log-axis sentinel gates', () {
    const size = Size(400, 400);

    test('box plot skips non-positive summary values on log Y', () async {
      final series = BoxPlotSeries(
        boxes: [
          BoxPlotItem(position: 0, min: -2, q1: -1, median: 0, q3: 1, max: 2),
        ],
      );
      final logConfig = _config(scale: ScaleSpec.logY, yMin: 0.1, yMax: 10);
      final logPixels = await _pixels(size, (canvas) {
        BoxPlotSeriesRenderer().render(
          canvas,
          _ctx(logConfig, size),
          SampledBoxPlotSeries(series, series.boxes),
          _red,
        );
      });
      // No stroke may streak to the edge from the -230 sentinel.
      expect(_strokePixels(logPixels, size), 0);

      // Control: the same box is drawn on a linear Y axis.
      final linearConfig = _config();
      final linearPixels = await _pixels(size, (canvas) {
        BoxPlotSeriesRenderer().render(
          canvas,
          _ctx(linearConfig, size),
          SampledBoxPlotSeries(series, series.boxes),
          _red,
        );
      });
      expect(_strokePixels(linearPixels, size), greaterThan(0));
    });

    test('box plot skips a non-positive outlier on log Y', () async {
      // The five-number summary is positive, but the single outlier is
      // negative — the RAW value must be tested, not its mapped pixel.
      final series = BoxPlotSeries(
        boxes: [
          BoxPlotItem(
            position: 1,
            min: 1,
            q1: 2,
            median: 3,
            q3: 4,
            max: 5,
            outliers: const [-3],
          ),
        ],
      );
      final config = _config(scale: ScaleSpec.logY, yMin: 0.1, yMax: 10);
      final ctx = _ctx(config, size);
      final pixels = await _pixels(size, (canvas) {
        BoxPlotSeriesRenderer().render(
          canvas,
          ctx,
          SampledBoxPlotSeries(series, series.boxes),
          _red,
        );
      });
      // The box itself is drawn, but the negative outlier must not be
      // painted at the -230 sentinel column far to the left of the box.
      final boxLeft = ctx.mapX(1 - 0.25).round();
      var stray = 0;
      for (var y = 0; y < size.height; y++) {
        for (var x = 0; x < boxLeft - 5; x++) {
          final i = (y * size.width.toInt() + x) * 4;
          if (pixels[i] >= 250 && pixels[i + 1] <= 40 && pixels[i + 2] <= 40) {
            stray++;
          }
        }
      }
      expect(stray, 0, reason: 'negative outlier must not streak left');
      // Control: the valid box is still drawn.
      expect(_strokePixels(pixels, size), greaterThan(0));
    });

    test('bar chart skips edges that cross zero on log X', () async {
      final series = BarChartSeries(
        bars: [BarChartItem(position: 0.2, length: 3)],
        barWidth: 0.8,
      );
      final logConfig = _config(scale: ScaleSpec.logX, xMin: 0.1, xMax: 10);
      final logPixels = await _pixels(size, (canvas) {
        BarChartSeriesRenderer().render(
          canvas,
          _ctx(logConfig, size),
          SampledBarChartSeries(series, series.bars),
          _red,
        );
      });
      expect(_strokePixels(logPixels, size), 0);

      final linearConfig = _config();
      final linearPixels = await _pixels(size, (canvas) {
        BarChartSeriesRenderer().render(
          canvas,
          _ctx(linearConfig, size),
          SampledBarChartSeries(series, series.bars),
          _red,
        );
      });
      expect(_strokePixels(linearPixels, size), greaterThan(0));
    });
  });

  group('field endpoint helpers', () {
    test('slope segment rejects a NaN lengthPx', () {
      const origin = Offset(10, 20);
      final segment = slopeFieldSegmentEndpoints(
        originPx: origin,
        rawDeltaPx: const Offset(5, 0),
        lengthPx: double.nan,
      );
      expect(segment.start, origin);
      expect(segment.end, origin);
      // The legacy test hook still delegates to the production path.
      expect(
        slopeFieldSegmentEndpoints(
          originPx: origin,
          rawDeltaPx: const Offset(5, 0),
          lengthPx: double.nan,
        ).end,
        origin,
      );
    });

    test('vector-field scaling helper is callable by its production name', () {
      final scaled = scaleVectorFieldPixelDelta(
        rawDelta: const Offset(3, 4),
        maxAllowedPx: 10,
        maxPixelMagnitude: 5,
        normalize: true,
      );
      expect(scaled.distance, closeTo(10, 1e-12));
    });
  });

  group('vector-field magnitude coloring', () {
    test('non-finite magnitude falls back to the base color', () {
      const fallback = Color(0xFF00FF00);
      for (final magnitude in [double.infinity, double.nan]) {
        expect(
          VectorFieldSeriesRenderer.colorForMagnitude(
            magnitude: magnitude,
            magColors: const [_red, _blue],
            magMin: 0,
            magMax: 1,
            fallback: fallback,
            opacity: 1,
          ),
          fallback,
        );
      }
    });

    test('zero-width ramp at large magnitudes does not divide by zero', () {
      // 1e-9 is below one ULP at ~1e7: the old magMax = magMin + 1e-9
      // left a zero span and a NaN ramp index (floor() then throws).
      expect(
        () => VectorFieldSeriesRenderer.colorForMagnitude(
          magnitude: 1e7,
          magColors: const [_red, _blue],
          magMin: 1e7,
          magMax: 1e7,
          fallback: _blue,
          opacity: 1,
        ),
        returnsNormally,
      );
      expect(
        VectorFieldSeriesRenderer.colorForMagnitude(
          magnitude: 1e7,
          magColors: const [_red, _blue],
          magMin: 1e7,
          magMax: 1e7,
          fallback: _blue,
          opacity: 1,
        ),
        _red,
      );
    });

    test('finite magnitude clamps to the ramp ends', () {
      expect(
        VectorFieldSeriesRenderer.colorForMagnitude(
          magnitude: 1e300,
          magColors: const [_red, _blue],
          magMin: 0,
          magMax: 1,
          fallback: _blue,
          opacity: 1,
        ),
        _blue,
      );
    });

    test('renderer survives a sample with non-finite magnitude', () async {
      const size = Size(200, 200);
      final config = _config();
      final series = VectorFieldSeries(
        dxExpression: '1',
        dyExpression: '0',
        resolution: 5,
        magnitudeColors: const [_red, _blue],
      );
      final pixels = await _pixels(size, (canvas) {
        VectorFieldSeriesRenderer().render(
          canvas,
          _ctx(config, size),
          SampledVectorFieldSeries(series, [
            const VectorFieldSample(0, 0, 1, 0, double.infinity),
          ]),
          _red,
        );
      });
      expect(_strokePixels(pixels, size), greaterThan(0));
    });
  });
}
