import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/series_renderers/frequency_polygon_series_renderer.dart';

/// End-to-end coverage for the first-class
/// [FrequencyPolygonSeries]: construction validation, Equatable/copyWith,
/// pixel rendering (including baseline closing and dashed strokes),
/// log-axis guards, empty data, and snap-to-curve.
const _red = Color(0xFF0000FF);

ResolvedConfig _config({ScaleSpec? scale}) => ResolvedConfig(
  viewport: const vp.ViewportSpec(
    xMin: -1,
    xMax: 4,
    yMin: -4,
    yMax: 4,
    lockAspectRatio: false,
  ),
  scale: scale ?? const ScaleSpec(),
);

PlotRenderContext _ctx(ResolvedConfig config) =>
    PlotRenderContext(config, const PanZoom(), const Size(400, 400));

Future<Uint8List> _pixels(
  FrequencyPolygonSeries series,
  ResolvedConfig config, {
  bool dash = false,
}) async {
  if (dash) {
    series = series.copyWith(dashPattern: const [6, 6]);
  }
  final size = const Size(400, 400);
  final ctx = _ctx(config);
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF));
  FrequencyPolygonSeriesRenderer().render(
    canvas,
    ctx,
    SampledFrequencyPolygonSeries(series, series.points),
    _red,
  );
  final image = await recorder.endRecording().toImage(400, 400);
  addTearDown(image.dispose);
  return (await image.toByteData(format: ImageByteFormat.rawRgba))!.buffer
      .asUint8List();
}

/// Number of pixels whose red channel dropped below the white
/// background — a cheap ink detector for blue strokes.
int _ink(Uint8List bytes) {
  var count = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    if (bytes[i] < 250) count++;
  }
  return count;
}

bool _hasInk(
  Uint8List bytes,
  double mathX,
  double mathY,
  ResolvedConfig config,
) {
  final ctx = _ctx(config);
  final cx = ctx.mapX(mathX).round();
  final cy = ctx.mapYForAxis(mathY, YAxisSide.left).round();
  for (var dy = -2; dy <= 2; dy++) {
    for (var dx = -2; dx <= 2; dx++) {
      final x = cx + dx;
      final y = cy + dy;
      if (x < 0 || y < 0 || x >= 400 || y >= 400) continue;
      if (bytes[(y * 400 + x) * 4] < 250) return true;
    }
  }
  return false;
}

void main() {
  group('FrequencyPolygonSeries model', () {
    test('construction validates finiteness in every build mode', () {
      expect(
        () => FrequencyPolygonPoint.checked(x: double.nan, y: 1),
        throwsArgumentError,
      );
      expect(
        () => FrequencyPolygonPoint.checked(x: 1, y: double.infinity),
        throwsArgumentError,
      );
      // A const literal bypasses the checked factory's assert-style path;
      // the series constructor re-validates with a throwing guard.
      expect(
        () => FrequencyPolygonSeries(
          points: const [FrequencyPolygonPoint(x: double.nan, y: 1)],
        ),
        throwsArgumentError,
      );
      expect(
        () => FrequencyPolygonSeries(points: const [], baseline: double.nan),
        throwsArgumentError,
      );
      expect(
        FrequencyPolygonSeries(
          points: const [FrequencyPolygonPoint(x: 0.5, y: 3)],
        ).closeAtBaseline,
        isTrue,
      );
    });

    test('Equatable props and copyWith round-trip', () {
      final pointA = FrequencyPolygonPoint(x: 0.5, y: 3);
      expect(pointA, FrequencyPolygonPoint(x: 0.5, y: 3));
      expect(pointA, isNot(FrequencyPolygonPoint(x: 0.5, y: 4)));
      expect(pointA.props, [0.5, 3]);

      final series = FrequencyPolygonSeries(
        points: const [
          FrequencyPolygonPoint(x: 0.5, y: 3),
          FrequencyPolygonPoint(x: 1.5, y: 7),
        ],
        label: 'A',
      );
      expect(series.props.length, 9); // 3 own fields + 6 baseProps
      expect(series.copyWith(), series);

      final changed = series.copyWith(
        points: const [FrequencyPolygonPoint(x: 9, y: 1)],
        closeAtBaseline: false,
        baseline: 2,
        clearLabel: true,
      );
      expect(changed.closeAtBaseline, isFalse);
      expect(changed.baseline, 2);
      expect(changed.label, isNull);
      expect(series.label, 'A');
      expect(series.closeAtBaseline, isTrue);
      expect(changed, isNot(series));
      expect(changed.props.length, 9);
    });
  });

  group('FrequencyPolygonSeries rendering', () {
    test('renderer registry resolves the new subtype', () {
      final series = FrequencyPolygonSeries(
        points: const [FrequencyPolygonPoint(x: 0, y: 1)],
      );
      expect(
        PlotPainterUtils.rendererFor(series),
        isA<FrequencyPolygonSeriesRenderer>(),
      );
    });

    test('draws a polyline through the vertices', () async {
      final config = _config();
      final series = FrequencyPolygonSeries(
        points: const [
          FrequencyPolygonPoint(x: 0, y: 1),
          FrequencyPolygonPoint(x: 1, y: 3),
          FrequencyPolygonPoint(x: 2, y: 2),
        ],
        closeAtBaseline: false,
      );
      final bytes = await _pixels(series, config);
      expect(_ink(bytes), greaterThan(0));
      expect(_hasInk(bytes, 0, 1, config), isTrue);
      expect(_hasInk(bytes, 1, 3, config), isTrue);
      expect(_hasInk(bytes, 2, 2, config), isTrue);
    });

    test('closeAtBaseline adds the two outer baseline segments', () async {
      final config = _config();
      final points = const [
        FrequencyPolygonPoint(x: 0, y: 1),
        FrequencyPolygonPoint(x: 2, y: 3),
      ];
      final open = await _pixels(
        FrequencyPolygonSeries(points: points, closeAtBaseline: false),
        config,
      );
      final closed = await _pixels(
        FrequencyPolygonSeries(points: points, closeAtBaseline: true),
        config,
      );
      // Midpoint of each closing segment: present only when closed.
      expect(_hasInk(closed, 0, 0.5, config), isTrue);
      expect(_hasInk(closed, 2, 1.5, config), isTrue);
      expect(_hasInk(open, 0, 0.5, config), isFalse);
      expect(_hasInk(open, 2, 1.5, config), isFalse);
      expect(_ink(closed), greaterThan(_ink(open)));
    });

    test('dashPattern produces a broken stroke', () async {
      final config = _config();
      final series = FrequencyPolygonSeries(
        points: const [
          FrequencyPolygonPoint(x: 0, y: 2),
          FrequencyPolygonPoint(x: 3, y: 2),
        ],
        closeAtBaseline: false,
      );
      final solid = await _pixels(series, config);
      final dashed = await _pixels(series, config, dash: true);
      expect(_ink(solid), greaterThan(0));
      expect(_ink(dashed), greaterThan(0));
      expect(_ink(dashed), lessThan(_ink(solid) * 0.85));
    });

    test(
      'log-axis guards skip unrepresentable vertices without streaks',
      () async {
        final config = _config(
          scale: const ScaleSpec(
            xScale: ScaleType.logarithmic,
            yScale: ScaleType.logarithmic,
          ),
        );
        final series = FrequencyPolygonSeries(
          points: const [
            FrequencyPolygonPoint(x: 1, y: 0),
            FrequencyPolygonPoint(x: 10, y: 0),
          ],
        );
        final bytes = await _pixels(series, config);
        expect(_ink(bytes), 0);
      },
    );

    test('empty data draws nothing and has no snap target', () async {
      final config = _config();
      final series = FrequencyPolygonSeries(points: const []);
      final bytes = await _pixels(series, config);
      expect(_ink(bytes), 0);
      final snap = FrequencyPolygonSeriesRenderer().snapTo(
        Offset(200, 200),
        _ctx(config),
        SampledFrequencyPolygonSeries(series, series.points),
      );
      expect(snap, isNull);
    });
  });

  group('FrequencyPolygonSeries snapTo', () {
    test('returns the nearest vertex with pixel distance', () {
      final config = _config();
      final series = FrequencyPolygonSeries(
        points: const [
          FrequencyPolygonPoint(x: 0, y: 1),
          FrequencyPolygonPoint(x: 2, y: 3),
        ],
      );
      final ctx = _ctx(config);
      final target = Offset(
        ctx.mapX(2).round().toDouble(),
        ctx.mapYForAxis(3, YAxisSide.left).round().toDouble(),
      );
      final snap = FrequencyPolygonSeriesRenderer().snapTo(
        target,
        ctx,
        SampledFrequencyPolygonSeries(series, series.points),
      );
      expect(snap, isNotNull);
      expect(snap!.x, 2);
      expect(snap.y, 3);
      expect(snap.pixelDistance, lessThan(2));
      expect(snap.series, same(series));
    });

    test('guard rejects log-unrepresentable vertices', () {
      final config = _config(
        scale: const ScaleSpec(yScale: ScaleType.logarithmic),
      );
      final series = FrequencyPolygonSeries(
        points: const [FrequencyPolygonPoint(x: 1, y: -2)],
      );
      final snap = FrequencyPolygonSeriesRenderer().snapTo(
        const Offset(200, 200),
        _ctx(config),
        SampledFrequencyPolygonSeries(series, series.points),
      );
      expect(snap, isNull);
    });
  });
}
