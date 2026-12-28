import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/constants.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/contour_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/function_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/implicit_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/polar_series_renderer.dart';

/// Implicit saddle-fill and polar pole-segmentation guards.
/// All assertions are pixel-based so they exercise the real renderer path
/// (no golden files — a white/red dominance check is enough here).
Matcher inRange(int lo, int hi) =>
    allOf(greaterThanOrEqualTo(lo), lessThanOrEqualTo(hi));

// The probe site is the exact saddle center, where the isoline and the
// complementary-fill boundary meet: antialiasing leaves a light-red pixel
// rather than pure red. Red dominance still distinguishes shaded from blank.
bool _redDominant(int pixel) {
  final r = (pixel >> 16) & 0xFF;
  final g = (pixel >> 8) & 0xFF;
  final b = pixel & 0xFF;
  return r > g && r > b;
}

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
}

Future<_Shot> _capture(
  SeriesRenderer renderer,
  SampledSeries sampled,
  ResolvedConfig config,
  Color color, {
  Size size = const Size(400, 400),
}) async {
  final ctx = PlotRenderContext(config, const PanZoom(), size);
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF));
  renderer.render(canvas, ctx, sampled, color);
  final side = size.width.toInt();
  final image = await recorder.endRecording().toImage(
    side,
    size.height.toInt(),
  );
  addTearDown(image.dispose);
  final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  return _Shot(side, bytes);
}

ResolvedConfig _config({
  double xMin = 0,
  double xMax = 2,
  double yMin = 0,
  double yMax = 2,
}) => ResolvedConfig().copyWith(
  viewport: vp.ViewportSpec(
    xMin: xMin,
    xMax: xMax,
    yMin: yMin,
    yMax: yMax,
    lockAspectRatio: false,
  ),
);

PlotRenderContext _ctxFor(ResolvedConfig config) =>
    PlotRenderContext(config, const PanZoom(), const Size(400, 400));

void main() {
  group('contour / implicit fill regressions', () {
    test(
      'empty contour levelColors normalizes to null and still renders',
      () async {
        final series = ContourSeries(
          expression: 'z',
          levelColors: const [],
          filled: true,
          fillOpacity: 1.0,
        );
        // An empty list counts as no colors at all.
        expect(series.levelColors, isNull);

        final sampled = SampledContourSeries(
          series,
          SampledGrid(
            Float64List.fromList(const [1.0, 1.0, 1.0, 1.0]),
            columns: 2,
            rows: 2,
            x: const AxisSpan(0, 2),
            y: const AxisSpan(0, 2),
          ),
          levels: const [0.5],
        );
        final config = _config();
        final shot = await _capture(
          ContourSeriesRenderer(),
          sampled,
          config,
          const Color(0xFFFF0000),
        );
        final ctx = _ctxFor(config);
        final cx = ctx.mapX(1).round();
        final cy = ctx.mapYForAxis(1, YAxisSide.left).round();
        expect(
          shot.at(cx, cy),
          PlotConstants.defaultHeatmapColors.last.toARGB32(),
          reason: 'the band above the only level is the brightest',
        );
      },
    );

    test(
      'function area fill honors opacity 0 and a custom fillColor',
      () async {
        SampledCurveSeries sampledFor(FunctionSeries series) =>
            SampledCurveSeries(
              series,
              SampledCurve(
                const [
                  SampledPoint(x: 0, y: 0, valid: true),
                  SampledPoint(x: 1, y: 1, valid: true),
                  SampledPoint(x: 2, y: 0, valid: true),
                ],
                const [0],
              ),
            );

        const red = Color(0xFFFF0000);
        final config = _config();
        final ctx = _ctxFor(config);
        final cx = ctx.mapX(1).round();
        final cy = ctx.mapYForAxis(0.25, YAxisSide.left).round();

        final hidden = FunctionSeries(
          expression: 'x',
          areaFill: PlotAreaFill(baseline: 0, fillOpacity: 1.0),
          style: const SeriesStyle(opacity: 0.0),
        );
        final hiddenShot = await _capture(
          FunctionSeriesRenderer(),
          sampledFor(hidden),
          config,
          red,
        );
        expect(
          hiddenShot.at(cx, cy),
          0xFFFFFFFF,
          reason: 'opacity: 0 must leave the fill fully transparent',
        );

        final custom = FunctionSeries(
          expression: 'x',
          areaFill: PlotAreaFill(
            baseline: 0,
            fillColor: const Color(0xFF0000FF),
            fillOpacity: 0.5,
          ),
        );
        final customShot = await _capture(
          FunctionSeriesRenderer(),
          sampledFor(custom),
          config,
          red,
        );
        final pixel = customShot.at(cx, cy);
        final r = (pixel >> 16) & 0xFF;
        final g = (pixel >> 8) & 0xFF;
        final b = pixel & 0xFF;
        expect(
          b,
          greaterThan(200),
          reason: 'custom blue fillColor must be used',
        );
        expect(
          r,
          inRange(90, 170),
          reason: 'fillOpacity 0.5 must blend the custom fill with the canvas',
        );
        expect(g, inRange(90, 170), reason: 'same blend on the green channel');
      },
    );

    test(
      'implicit saddle shading follows the marching-squares decider',
      () async {
        const red = Color(0xFFFF0000);
        final config = _config();
        final ctx = _ctxFor(config);
        final cx = ctx.mapX(1).round();
        final cy = ctx.mapYForAxis(1, YAxisSide.left).round();

        SampledImplicitSeries sample(List<double> values) =>
            SampledImplicitSeries(
              ImplicitSeries(expression: 'x >= 0'),
              // Row-major [D, C, A, B] for a single 2x2 cell.
              SampledGrid(
                Float64List.fromList(values),
                columns: 2,
                rows: 2,
                x: const AxisSpan(0, 2),
                y: const AxisSpan(0, 2),
              ),
              operator: ImplicitOperator.greaterEqual,
              rewrittenExpression: 'x',
            );

        Future<_Shot> shade(List<double> values) =>
            _capture(ImplicitSeriesRenderer(), sample(values), config, red);

        // Case 5 (A,C inside), center mean +1 -> the isoline connects
        // the B/D corners and the cell center is inside the shading.
        final inside5 = await shade(const [-1, 3, 3, -1]);
        expect(
          _redDominant(inside5.at(cx, cy)),
          isTrue,
          reason: 'case 5, center inside',
        );

        // Case 10 (B,D inside), center mean +1 -> same expectation.
        final inside10 = await shade(const [3, -1, -1, 3]);
        expect(
          _redDominant(inside10.at(cx, cy)),
          isTrue,
          reason: 'case 10, center inside',
        );

        // Center mean -0.5 -> keep the original corner triangles; the
        // center must stay outside the shading.
        final outside5 = await shade(const [-3, 1, 1, -1]);
        expect(
          outside5.at(cx, cy),
          0xFFFFFFFF,
          reason: 'case 5, center outside',
        );
      },
    );

    test('polar points form breaks subpaths at pole-sized jumps', () async {
      final series = PolarSeries.points(
        points: [math.Point<double>(0, 100), math.Point<double>(math.pi, 100)],
      );
      final config = _config(xMin: -2, xMax: 2, yMin: -2, yMax: 2);
      final shot = await _capture(
        PolarSeriesRenderer(),
        SampledRawSeries(series),
        config,
        const Color(0xFFFF0000),
      );
      // The two mapped points are ~20 000 px apart. Without jump
      // segmentation their connecting line streaks across the middle
      // of the canvas at y = mapY(0).
      final ctx = _ctxFor(config);
      final cy = ctx.mapYForAxis(0, YAxisSide.left).round();
      final cx = ctx.mapX(0).round();
      for (final x in [cx - 50, cx, cx + 50]) {
        expect(shot.at(x, cy), 0xFFFFFFFF, reason: 'no pole streak at x=$x');
      }
    });
  });
}
