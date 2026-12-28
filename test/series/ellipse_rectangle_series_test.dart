// EllipseSeries and RectangleSeries: construction validation, sampling,
// analytic rendering, snapping, viewport fitting and registry wiring.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/drawing/path_utils.dart';
import 'package:plotter/src/rendering/series_renderers/arc_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/circle_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/ellipse_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/rectangle_series_renderer.dart';

import '../support/fit.dart';

ResolvedConfig _config({
  double xMin = -5,
  double xMax = 5,
  double yMin = -5,
  double yMax = 5,
  ScaleSpec scale = const ScaleSpec(),
}) => ResolvedConfig().copyWith(
  viewport: vp.ViewportSpec(
    xMin: xMin,
    xMax: xMax,
    yMin: yMin,
    yMax: yMax,
    lockAspectRatio: false,
  ),
  scale: scale,
);

PlotRenderContext _ctx(
  ResolvedConfig config, {
  Size size = const Size(200, 200),
}) => PlotRenderContext(config, const PanZoom(), size);

Future<int> _inkCount(
  void Function(Canvas canvas, Size size) paint, {
  Size size = const Size(200, 200),
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
  paint(canvas, size);
  final image = await recorder.endRecording().toImage(
    size.width.toInt(),
    size.height.toInt(),
  );
  addTearDown(image.dispose);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  var ink = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    if (bytes[i] != 255 || bytes[i + 1] != 255 || bytes[i + 2] != 255) ink++;
  }
  return ink;
}

Future<T> _only<T extends SampledSeries>(
  List<PlotSeries> series, {
  PlotParameters parameters = PlotParameters.empty,
}) async {
  final frame = await SyncExpressionSampler().sample(
    PlotSampleRequest(
      spec: PlotSpec(series: series),
      config: ResolvedConfig(),
      parameters: parameters,
      panZoom: const PanZoom(),
      size: const Size(200, 200),
      revision: 0,
    ),
  );
  return frame.series.single as T;
}

void main() {
  group('construction validation', () {
    test('ellipse rejects non-positive, non-finite and NaN parameters', () {
      expect(
        () => EllipseSeries(center: PlotPoint.zero, radiusX: '0', radiusY: '1'),
        throwsArgumentError,
      );
      expect(
        () =>
            EllipseSeries(center: PlotPoint.zero, radiusX: '1', radiusY: '-1'),
        throwsArgumentError,
      );
      expect(
        () => EllipseSeries(
          center: PlotPoint.zero,
          radiusX: '${double.nan}',
          radiusY: '1',
        ),
        throwsArgumentError,
      );
      expect(
        () => EllipseSeries(
          center: const PlotPoint.at(double.infinity, 0),
          radiusX: '1',
          radiusY: '1',
        ),
        throwsArgumentError,
      );
      expect(
        () => EllipseSeries(center: PlotPoint.zero, radiusX: '', radiusY: '1'),
        throwsArgumentError,
      );
    });

    test('rectangle rejects non-positive, non-finite and NaN parameters', () {
      expect(
        () => RectangleSeries(center: PlotPoint.zero, width: '0', height: '1'),
        throwsArgumentError,
      );
      expect(
        () => RectangleSeries(center: PlotPoint.zero, width: '1', height: '-2'),
        throwsArgumentError,
      );
      expect(
        () => RectangleSeries(
          center: PlotPoint.zero,
          width: '1',
          height: '${double.infinity}',
        ),
        throwsArgumentError,
      );
      expect(
        () => RectangleSeries(
          center: const PlotPoint.at(0, double.nan),
          width: '1',
          height: '1',
        ),
        throwsArgumentError,
      );
    });

    test('expression radii and sides are accepted unchecked', () {
      expect(
        () => EllipseSeries(
          center: PlotPoint('a', 'b'),
          radiusX: 'r',
          radiusY: '2*r',
        ),
        returnsNormally,
      );
      expect(
        () => RectangleSeries(
          center: PlotPoint('a', 'b'),
          width: 'w',
          height: 'h',
        ),
        returnsNormally,
      );
    });
  });

  group('props, equality and copyWith', () {
    test('mutating a geometry field breaks equality', () {
      final a = EllipseSeries(
        center: PlotPoint.zero,
        radiusX: '1',
        radiusY: '2',
      );
      expect(
        a,
        EllipseSeries(center: PlotPoint.zero, radiusX: '1', radiusY: '2'),
      );
      expect(
        a,
        isNot(
          EllipseSeries(center: PlotPoint.zero, radiusX: '3', radiusY: '2'),
        ),
      );
      expect(
        a,
        isNot(
          EllipseSeries(center: PlotPoint.zero, radiusX: '1', radiusY: '3'),
        ),
      );
      expect(a, isNot(a.copyWith(filled: true)));
      expect(
        a,
        isNot(
          EllipseSeries(
            center: const PlotPoint.at(1, 0),
            radiusX: '1',
            radiusY: '2',
          ),
        ),
      );

      final r = RectangleSeries(
        center: PlotPoint.zero,
        width: '1',
        height: '2',
      );
      expect(
        r,
        RectangleSeries(center: PlotPoint.zero, width: '1', height: '2'),
      );
      expect(r, isNot(r.copyWith(width: '3')));
      expect(r, isNot(r.copyWith(height: '3')));
      expect(r, isNot(r.copyWith(filled: true)));
    });

    test('copyWith revalidates and clears nullable fields', () {
      final ellipse = EllipseSeries(
        center: PlotPoint.zero,
        radiusX: '1',
        radiusY: '2',
        label: 'e',
      );
      expect(ellipse.copyWith().label, 'e');
      expect(ellipse.copyWith(clearLabel: true).label, isNull);
      expect(ellipse.copyWith(radiusX: '3').radiusX, '3');
      expect(() => ellipse.copyWith(radiusY: '-1'), throwsArgumentError);

      final rectangle = RectangleSeries(
        center: PlotPoint.zero,
        width: '1',
        height: '2',
        label: 'r',
      );
      expect(rectangle.copyWith().label, 'r');
      expect(rectangle.copyWith(clearLabel: true).label, isNull);
      expect(rectangle.copyWith(width: '3').width, '3');
      expect(() => rectangle.copyWith(height: '0'), throwsArgumentError);
    });
  });

  group('sampling', () {
    test(
      'ellipse resolves its centre and both radii from parameters',
      () async {
        final sampled = await _only<SampledEllipseSeries>([
          EllipseSeries(
            center: PlotPoint('a', 'b'),
            radiusX: 'r',
            radiusY: '2*r',
          ),
        ], parameters: const PlotParameters({'a': 1, 'b': 2, 'r': 3}));
        expect(sampled.center, const Offset(1, 2));
        expect(sampled.radiusX, 3);
        expect(sampled.radiusY, 6);
        expect(sampled.isDefined, isTrue);
      },
    );

    test(
      'rectangle resolves its centre and both sides from parameters',
      () async {
        final sampled = await _only<SampledRectangleSeries>([
          RectangleSeries(
            center: PlotPoint('a', 'b'),
            width: 'w',
            height: 'h',
            filled: true,
          ),
        ], parameters: const PlotParameters({'a': -1, 'b': 4, 'w': 5, 'h': 6}));
        expect(sampled.center, const Offset(-1, 4));
        expect(sampled.width, 5);
        expect(sampled.height, 6);
        expect(sampled.isDefined, isTrue);
      },
    );

    test('a degenerate evaluated shape is sampled but undefined', () async {
      final ellipse = await _only<SampledEllipseSeries>([
        EllipseSeries(center: PlotPoint.zero, radiusX: 'r', radiusY: '1'),
      ], parameters: const PlotParameters({'r': 0}));
      expect(ellipse.isDefined, isFalse);

      final rectangle = await _only<SampledRectangleSeries>([
        RectangleSeries(center: PlotPoint.zero, width: '1', height: 'h'),
      ], parameters: const PlotParameters({'h': -1}));
      expect(rectangle.isDefined, isFalse);
    });

    test('the sampler keeps both shapes in declaration order', () async {
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(
            series: [
              EllipseSeries(center: PlotPoint.zero, radiusX: '2', radiusY: '1'),
              RectangleSeries(center: PlotPoint.zero, width: '2', height: '2'),
            ],
          ),
          config: ResolvedConfig(),
          panZoom: const PanZoom(),
          size: const Size(200, 200),
          revision: 0,
        ),
      );
      expect(frame.series.map((s) => s.runtimeType), [
        SampledEllipseSeries,
        SampledRectangleSeries,
      ]);
    });
  });

  group('analytic rendering', () {
    test('ellipse renders an analytic oval with ink', () async {
      final config = _config();
      final ctx = _ctx(config);
      final ellipse = EllipseSeries(
        center: PlotPoint.zero,
        radiusX: '2',
        radiusY: '1',
      );
      final ink = await _inkCount((canvas, size) {
        EllipseSeriesRenderer().render(
          canvas,
          ctx,
          SampledEllipseSeries(ellipse, ellipse.center.literalOffset!, 2, 1),
          Colors.red,
        );
      });
      expect(ink, greaterThan(20));
    });

    test('filled ellipse paints more ink than outline-only', () async {
      final config = _config();
      final ctx = _ctx(config);
      Future<int> ink(bool filled) => _inkCount((canvas, size) {
        final ellipse = EllipseSeries(
          center: PlotPoint.zero,
          radiusX: '2',
          radiusY: '1',
          filled: filled,
        );
        EllipseSeriesRenderer().render(
          canvas,
          ctx,
          SampledEllipseSeries(ellipse, ellipse.center.literalOffset!, 2, 1),
          Colors.red,
        );
      });
      expect(await ink(true), greaterThan(await ink(false)));
    });

    test('rectangle renders its four exact edges with ink', () async {
      final config = _config();
      final ctx = _ctx(config);
      final rectangle = RectangleSeries(
        center: PlotPoint.zero,
        width: '4',
        height: '2',
      );
      final ink = await _inkCount((canvas, size) {
        RectangleSeriesRenderer().render(
          canvas,
          ctx,
          SampledRectangleSeries(
            rectangle,
            rectangle.center.literalOffset!,
            4,
            2,
          ),
          Colors.blue,
        );
      });
      expect(ink, greaterThan(20));
    });

    test('filled rectangle paints more ink than outline-only', () async {
      final config = _config();
      final ctx = _ctx(config);
      Future<int> ink(bool filled) => _inkCount((canvas, size) {
        final rectangle = RectangleSeries(
          center: PlotPoint.zero,
          width: '4',
          height: '2',
          filled: filled,
        );
        RectangleSeriesRenderer().render(
          canvas,
          ctx,
          SampledRectangleSeries(
            rectangle,
            rectangle.center.literalOffset!,
            4,
            2,
          ),
          Colors.blue,
        );
      });
      expect(await ink(true), greaterThan(await ink(false)));
    });

    test('log axes fall back to mapped polylines for both shapes', () async {
      final config = _config(
        xMin: 1,
        xMax: 100,
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
      );
      final ctx = _ctx(config);
      final ellipse = EllipseSeries(
        center: PlotPoint.zero,
        radiusX: '1',
        radiusY: '1',
      );
      final ellipseInk = await _inkCount((canvas, size) {
        EllipseSeriesRenderer().render(
          canvas,
          ctx,
          SampledEllipseSeries(ellipse, const Offset(2, 0), 1, 1),
          Colors.red,
        );
      });
      expect(ellipseInk, greaterThan(0));

      final rectangle = RectangleSeries(
        center: PlotPoint.zero,
        width: '1',
        height: '1',
      );
      final rectangleInk = await _inkCount((canvas, size) {
        RectangleSeriesRenderer().render(
          canvas,
          ctx,
          SampledRectangleSeries(rectangle, const Offset(2, 0), 2, 2),
          Colors.blue,
        );
      });
      expect(rectangleInk, greaterThan(0));
    });

    test('an undefined shape paints nothing', () async {
      final config = _config();
      final ctx = _ctx(config);
      final ellipse = EllipseSeries(
        center: PlotPoint.zero,
        radiusX: '1',
        radiusY: '1',
      );
      final rectangle = RectangleSeries(
        center: PlotPoint.zero,
        width: '1',
        height: '1',
      );
      expect(
        await _inkCount((canvas, size) {
          EllipseSeriesRenderer().render(
            canvas,
            ctx,
            SampledEllipseSeries(ellipse, Offset.zero, 0, 1),
            Colors.red,
          );
        }),
        0,
      );
      expect(
        await _inkCount((canvas, size) {
          RectangleSeriesRenderer().render(
            canvas,
            ctx,
            SampledRectangleSeries(rectangle, Offset.zero, 1, double.nan),
            Colors.blue,
          );
        }),
        0,
      );
    });
  });

  group('snapTo', () {
    test('ellipse snaps to the point on its outline', () {
      final config = _config();
      final ctx = _ctx(config);
      final ellipse = EllipseSeries(
        center: PlotPoint.zero,
        radiusX: '2',
        radiusY: '1',
      );
      final pointer = Offset(ctx.mapX(2), ctx.mapY(0));
      final result = EllipseSeriesRenderer().snapTo(
        pointer,
        ctx,
        SampledEllipseSeries(ellipse, Offset.zero, 2, 1),
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(2, 1e-6));
      expect(result.y, closeTo(0, 1e-6));
    });

    test('rectangle snaps to its nearest edge', () {
      final config = _config();
      final ctx = _ctx(config);
      final rectangle = RectangleSeries(
        center: PlotPoint.zero,
        width: '4',
        height: '2',
      );
      final pointer = Offset(ctx.mapX(0), ctx.mapY(3));
      final result = RectangleSeriesRenderer().snapTo(
        pointer,
        ctx,
        SampledRectangleSeries(rectangle, Offset.zero, 4, 2),
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(0, 1e-6));
      expect(result.y, closeTo(1, 1e-6));
    });
  });

  group('fitting', () {
    test('frame fit includes both shapes from their analytic extents', () {
      final ellipse = EllipseSeries(
        center: PlotPoint.zero,
        radiusX: '2',
        radiusY: '1',
      );
      final rectangle = RectangleSeries(
        center: PlotPoint.zero,
        width: '4',
        height: '2',
      );
      final ellipseFit = fitSampled(
        PlotFrame(
          series: [SampledEllipseSeries(ellipse, Offset.zero, 2, 1)],
          revision: 1,
        ),
        window: const vp.ViewportSpec(),
      );
      expect(ellipseFit, isNotNull);
      expect(ellipseFit!.xMin, closeTo(-2.4, 1e-9));
      expect(ellipseFit.xMax, closeTo(2.4, 1e-9));
      expect(ellipseFit.yMin, closeTo(-1.2, 1e-9));
      expect(ellipseFit.yMax, closeTo(1.2, 1e-9));

      final rectangleFit = fitSampled(
        PlotFrame(
          series: [SampledRectangleSeries(rectangle, Offset.zero, 4, 2)],
          revision: 1,
        ),
        window: const vp.ViewportSpec(),
      );
      expect(rectangleFit, isNotNull);
      expect(rectangleFit!.xMin, closeTo(-2.4, 1e-9));
      expect(rectangleFit.xMax, closeTo(2.4, 1e-9));
      expect(rectangleFit.yMin, closeTo(-1.2, 1e-9));
      expect(rectangleFit.yMax, closeTo(1.2, 1e-9));
    });

    test('expression auto-fit includes both shapes', () {
      const viewport = vp.ViewportSpec(
        xMin: -10,
        xMax: 10,
        yMin: -10,
        yMax: 10,
      );
      final fitted = fitSeries([
        EllipseSeries(
          center: const PlotPoint.at(3, 3),
          radiusX: '2',
          radiusY: '1',
        ),
        RectangleSeries(
          center: const PlotPoint.at(-3, -3),
          width: '2',
          height: '4',
        ),
      ], window: viewport);
      expect(fitted, isNotNull);
      expect(fitted!.xMax, greaterThanOrEqualTo(5));
      expect(fitted.xMin, lessThanOrEqualTo(-4));
      expect(fitted.yMax, greaterThanOrEqualTo(4));
      expect(fitted.yMin, lessThanOrEqualTo(-5));
    });
  });

  test('both shapes have registered built-in renderers', () {
    expect(
      SeriesRendererRegistry.rendererFor(
        EllipseSeries(center: PlotPoint.zero, radiusX: '1', radiusY: '1'),
      ),
      isA<EllipseSeriesRenderer>(),
    );
    expect(
      SeriesRendererRegistry.rendererFor(
        RectangleSeries(center: PlotPoint.zero, width: '1', height: '1'),
      ),
      isA<RectangleSeriesRenderer>(),
    );
  });

  group('analyticOvalPath & corner-fill regression', () {
    test('builds accurate ellipse metrics and handles degenerate rects', () {
      const oval = Rect.fromLTRB(
        50,
        100,
        250,
        220,
      ); // rx=100, ry=60, cx=150, cy=160
      final path = analyticOvalPath(oval);
      final bounds = path.getBounds();
      expect(bounds.left, closeTo(oval.left, 1e-3));
      expect(bounds.top, closeTo(oval.top, 1e-3));
      expect(bounds.right, closeTo(oval.right, 1e-3));
      expect(bounds.bottom, closeTo(oval.bottom, 1e-3));

      final metric = path.computeMetrics().single;
      for (var k = 0; k <= 32; k++) {
        final pos = metric
            .getTangentForOffset(metric.length * k / 32)!
            .position;
        final nx = (pos.dx - 150) / 100;
        final ny = (pos.dy - 160) / 60;
        expect(nx * nx + ny * ny, closeTo(1.0, 2e-4));
      }

      final circle = analyticOvalPath(
        Rect.fromCircle(center: const Offset(200, 200), radius: 100),
      );
      expect(
        circle.computeMetrics().single.length,
        closeTo(2 * math.pi * 100, 0.5),
      );

      for (final bad in const [
        Rect.zero,
        Rect.fromLTRB(10, 10, 10, 50),
        Rect.fromLTRB(double.nan, 0, 10, 10),
        Rect.fromLTRB(0, 0, -5, 10),
      ]) {
        expect(analyticOvalPath(bad).computeMetrics(), isEmpty);
      }
    });

    Future<Uint8List> renderRaw600(
      double halfSpan,
      void Function(Canvas canvas, PlotRenderContext ctx) draw,
    ) async {
      const size = Size(600, 600);
      final cfg = ResolvedConfig(
        viewport: vp.ViewportSpec(
          xMin: -halfSpan,
          xMax: halfSpan,
          yMin: -halfSpan,
          yMax: halfSpan,
          lockAspectRatio: false,
        ),
        theme: const PlotTheme(padding: EdgeInsets.zero),
      );
      final ctx = PlotRenderContext(cfg, const PanZoom(), size);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
      )..drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF));
      draw(canvas, ctx);
      final picture = recorder.endRecording();
      final image = await picture.toImage(600, 600);
      addTearDown(image.dispose);
      return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
    }

    int pixelAt600(Uint8List bytes, int x, int y) {
      final idx = (y * 600 + x) * 4;
      return (bytes[idx + 3] << 24) |
          (bytes[idx] << 16) |
          (bytes[idx + 1] << 8) |
          bytes[idx + 2];
    }

    test('unfilled zoomed CircleSeries leaves bounding-box corners clean white across zoom tiers', () async {
      const strokeColor = Color(0xFF60A5FA);
      final circle = CircleSeries(
        center: PlotPoint.zero,
        radius: '1',
        color: strokeColor,
        style: const SeriesStyle(color: strokeColor, lineWidth: 2),
      );
      final sampled = SampledCircleSeries(circle, Offset.zero, 1.0);

      // Cover Skia GrOvalOpFactory small (120 px), medium (250 px), and
      // large 9-patch (375 px) pixel-radius tiers on a 600x600 canvas.
      const tiers = <({double halfSpan, List<(int, int)> corners, int probeY})>[
        (
          halfSpan: 2.5, // r = 120 px
          corners: [(190, 190), (410, 190), (190, 410), (410, 410)],
          probeY: 300,
        ),
        (
          halfSpan: 1.2, // r = 250 px
          corners: [(70, 70), (530, 70), (70, 530), (530, 530)],
          probeY: 300,
        ),
        (
          halfSpan: 0.8, // r = 375 px (9-patch threshold)
          corners: [(15, 15), (585, 15), (15, 585), (585, 585)],
          probeY: 10,
        ),
      ];

      for (final tier in tiers) {
        final bytes = await renderRaw600(
          tier.halfSpan,
          (canvas, ctx) =>
              CircleSeriesRenderer().render(canvas, ctx, sampled, strokeColor),
        );

        for (final corner in tier.corners) {
          expect(
            pixelAt600(bytes, corner.$1, corner.$2),
            equals(0xFFFFFFFF),
            reason:
                'Corner $corner at halfSpan=${tier.halfSpan} should remain unfilled white background',
          );
        }
        expect(pixelAt600(bytes, 300, 300), equals(0xFFFFFFFF));

        var hasStrokeInk = false;
        for (var x = 0; x < 600; x++) {
          if (pixelAt600(bytes, x, tier.probeY) != 0xFFFFFFFF) {
            hasStrokeInk = true;
            break;
          }
        }
        expect(
          hasStrokeInk,
          isTrue,
          reason:
              'Circle perimeter at halfSpan=${tier.halfSpan} should carry stroke ink',
        );
      }
    });

    test('unfilled zoomed EllipseSeries and full ArcSeries leave corners clean white', () async {
      const strokeColor = Color(0xFF60A5FA);
      final ellipse = EllipseSeries(
        center: PlotPoint.zero,
        radiusX: '1',
        radiusY: '0.8',
        color: strokeColor,
        style: const SeriesStyle(color: strokeColor, lineWidth: 2),
      );
      final sampledEllipse = SampledEllipseSeries(
        ellipse,
        Offset.zero,
        1.0,
        0.8,
      );
      final ellipseBytes = await renderRaw600(
        1.2,
        (canvas, ctx) => EllipseSeriesRenderer().render(
          canvas,
          ctx,
          sampledEllipse,
          strokeColor,
        ),
      );
      for (final corner in const [
        (70, 120),
        (530, 120),
        (70, 480),
        (530, 480),
      ]) {
        expect(pixelAt600(ellipseBytes, corner.$1, corner.$2), 0xFFFFFFFF);
      }
      expect(pixelAt600(ellipseBytes, 300, 300), 0xFFFFFFFF);
      expect(pixelAt600(ellipseBytes, 550, 300), isNot(0xFFFFFFFF));

      final arc = ArcSeries(
        center: PlotPoint.zero,
        radius: '1',
        startAngle: '0',
        endAngle: '2*pi',
        color: strokeColor,
        style: const SeriesStyle(color: strokeColor, lineWidth: 2),
      );
      final sampledArc = SampledArcSeries(
        arc,
        Offset.zero,
        1.0,
        0.0,
        2 * math.pi,
      );
      final arcBytes = await renderRaw600(
        1.2,
        (canvas, ctx) =>
            ArcSeriesRenderer().render(canvas, ctx, sampledArc, strokeColor),
      );
      for (final corner in const [(70, 70), (530, 70), (70, 530), (530, 530)]) {
        expect(pixelAt600(arcBytes, corner.$1, corner.$2), 0xFFFFFFFF);
      }
      expect(pixelAt600(arcBytes, 300, 300), 0xFFFFFFFF);
      expect(pixelAt600(arcBytes, 550, 300), isNot(0xFFFFFFFF));
    });
  });
}
