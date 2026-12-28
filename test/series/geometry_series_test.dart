// First-class analytical geometry series.
//
// Covers construction validation, Equatable props / copyWith, viewport
// clipping of infinite lines and rays, analytic circle / arc rendering,
// log-axis guards, snapTo, and empty / degenerate input.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/angle_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/arc_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/circle_series_renderer.dart';
import 'package:plotter/src/rendering/drawing/geometry_helpers.dart';
import 'package:plotter/src/rendering/series_renderers/line_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/polygon_series_renderer.dart';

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
  var count = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    // Any channel below the white background counts — this also catches
    // pure red / green / blue strokes.
    if (bytes[i] < 200 || bytes[i + 1] < 200 || bytes[i + 2] < 200) count++;
  }
  return count;
}

void main() {
  group('geometry series construction validation', () {
    test('Segment / Line / Ray reject non-finite and degenerate inputs', () {
      expect(
        () => SegmentSeries(
          start: PlotPoint.at(double.nan, 0),
          end: PlotPoint.zero,
        ),
        throwsArgumentError,
      );
      expect(
        () => SegmentSeries(
          start: PlotPoint.zero,
          end: PlotPoint.at(0, double.infinity),
        ),
        throwsArgumentError,
      );
      expect(
        () => LineSeries(point1: PlotPoint.zero, point2: PlotPoint.zero),
        throwsArgumentError,
      );
      expect(
        () => LineSeries(
          point1: PlotPoint.zero,
          point2: PlotPoint.at(double.nan, 1),
        ),
        throwsArgumentError,
      );
      expect(
        () => RaySeries(origin: PlotPoint.zero, through: PlotPoint.zero),
        throwsArgumentError,
      );
      expect(
        () => RaySeries.fromDirection(
          origin: PlotPoint.at(double.infinity, 0),
          direction: const Offset(1, 0),
        ),
        throwsArgumentError,
      );
    });

    test('Circle / Arc reject bad radius and non-finite angles', () {
      expect(
        () => CircleSeries(center: PlotPoint.zero, radius: '0'),
        throwsArgumentError,
      );
      expect(
        () => CircleSeries(center: PlotPoint.zero, radius: '${double.nan}'),
        throwsArgumentError,
      );
      expect(
        () => CircleSeries(
          center: const PlotPoint.at(double.nan, 0),
          radius: '1',
        ),
        throwsArgumentError,
      );
      expect(
        () => ArcSeries(
          center: PlotPoint.zero,
          radius: '1',
          startAngle: '${double.infinity}',
          endAngle: '1',
        ),
        throwsArgumentError,
      );
      expect(
        () => ArcSeries(
          center: PlotPoint.zero,
          radius: '-1',
          startAngle: '0',
          endAngle: '1',
        ),
        throwsArgumentError,
      );
    });

    test('Polygon allows empty input but rejects non-finite vertices', () {
      expect(PolygonSeries(vertices: const []).vertices, isEmpty);
      expect(
        () => PolygonSeries(vertices: [const PlotPoint.at(0, double.nan)]),
        throwsArgumentError,
      );
    });

    test('Angle rejects zero-length arms and bad radius', () {
      expect(
        () => AngleSeries(
          point1: PlotPoint.zero,
          vertex: PlotPoint.zero,
          point2: const PlotPoint.at(1, 0),
        ),
        throwsArgumentError,
      );
      expect(
        () => AngleSeries(
          point1: const PlotPoint.at(1, 0),
          vertex: PlotPoint.zero,
          point2: PlotPoint.zero,
        ),
        throwsArgumentError,
      );
      expect(
        () => AngleSeries(
          point1: const PlotPoint.at(1, 0),
          vertex: PlotPoint.zero,
          point2: const PlotPoint.at(0, 1),
          radius: '0',
        ),
        throwsArgumentError,
      );
    });
  });

  group('geometry series props and copyWith', () {
    test('mutating a geometry field breaks equality', () {
      final a = SegmentSeries(
        start: PlotPoint.zero,
        end: const PlotPoint.at(1, 1),
      );
      final b = SegmentSeries(
        start: PlotPoint.zero,
        end: const PlotPoint.at(1, 1),
      );
      final c = SegmentSeries(
        start: PlotPoint.zero,
        end: const PlotPoint.at(2, 1),
      );
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(equals(c)));
    });

    test('copyWith revalidates and sentinel clears nullable fields', () {
      final circle = CircleSeries(
        center: PlotPoint.zero,
        radius: '1',
        label: 'c',
      );
      expect(circle.copyWith().label, 'c');
      expect(circle.copyWith(clearLabel: true).label, isNull);
      expect(circle.copyWith(radius: '2').radius, '2');
      expect(() => circle.copyWith(radius: '-1'), throwsArgumentError);

      final polygon = PolygonSeries(
        vertices: const [PlotPoint.at(0, 0), PlotPoint.at(1, 0)],
        closed: false,
      );
      expect(polygon.copyWith(closed: true).closed, isTrue);
      expect(
        () => polygon.copyWith(vertices: [const PlotPoint.at(0, double.nan)]),
        throwsArgumentError,
      );
    });
  });

  group('viewport clipping of lines and rays', () {
    test('infinite diagonal line clips to both rectangle corners', () {
      final rect = Rect.fromLTWH(-5, -5, 10, 10);
      final clip = clipLineToWorldRect(Offset.zero, const Offset(1, 1), rect);
      expect(clip, isNotNull);
      expect(clip!.tStart, closeTo(-5, 1e-12));
      expect(clip.tEnd, closeTo(5, 1e-12));
      expect(clip.tStart * 1 + 0, closeTo(-5, 1e-12));
    });

    test('steep line clips to top and bottom edges', () {
      final rect = Rect.fromLTWH(-5, -5, 10, 10);
      final clip = clipLineToWorldRect(Offset.zero, const Offset(1, 10), rect);
      expect(clip, isNotNull);
      expect(10 * clip!.tEnd, closeTo(5, 1e-12));
      expect(clip.tEnd, closeTo(0.5, 1e-12));
      expect(clip.tStart, closeTo(-0.5, 1e-12));
    });

    test('parallel line outside the rectangle is dropped', () {
      expect(
        clipLineToWorldRect(
          const Offset(20, 0),
          const Offset(0, 1),
          Rect.fromLTWH(-5, -5, 10, 10),
        ),
        isNull,
      );
    });

    test('ray pointing away from the viewport is not rendered', () {
      expect(
        clipLineToWorldRect(
          const Offset(10, 0),
          const Offset(1, 0),
          Rect.fromLTWH(-5, -5, 10, 10),
          tMin: 0,
        ),
        isNull,
      );
    });

    test('ray from inside reaches the viewport edge', () {
      final clip = clipLineToWorldRect(
        Offset.zero,
        const Offset(1, 0),
        Rect.fromLTWH(-5, -5, 10, 10),
        tMin: 0,
      );
      expect(clip, isNotNull);
      expect(clip!.tStart, 0);
      expect(clip.tEnd, closeTo(5, 1e-12));
      expect(clip.tEnd, lessThan(double.infinity));
    });

    test('linear mapping returns exactly two endpoints', () {
      final ctx = _ctx(_config());
      final mapped = mapWorldSegmentToCanvas(
        Offset.zero,
        const Offset(1, 1),
        ctx: ctx,
        yAxis: YAxisSide.left,
      ).canvas;
      expect(mapped, hasLength(2));
      expect(mapped.first.dx, closeTo(ctx.mapX(0), 1e-12));
      expect(mapped.last.dy, closeTo(ctx.mapY(1), 1e-12));
    });

    test(
      'line and ray renderers clip to live bounds without throwing',
      () async {
        final config = _config();
        final ctx = _ctx(config);
        final line = LineSeries(
          point1: const PlotPoint.at(-100, -100),
          point2: const PlotPoint.at(100, 100),
        );
        final ray = RaySeries.fromDirection(
          origin: PlotPoint.zero,
          direction: const Offset(1, 0.2),
        );
        final lineInk = await _inkCount((canvas, size) {
          LineSeriesRenderer().render(
            canvas,
            ctx,
            SampledLineSeries(
              line,
              line.point1.literalOffset!,
              line.point2.literalOffset!,
            ),
            Colors.blue,
          );
        });
        final rayInk = await _inkCount((canvas, size) {
          LineSeriesRenderer().render(
            canvas,
            ctx,
            SampledRaySeries(
              ray,
              ray.origin.literalOffset!,
              ray.through.literalOffset! - ray.origin.literalOffset!,
            ),
            Colors.blue,
          );
        });
        expect(lineInk, greaterThan(10));
        expect(rayInk, greaterThan(10));
      },
    );
  });

  group('analytic circle and arc rendering', () {
    test('circle renders analytic oval with ink', () async {
      final config = _config();
      final ctx = _ctx(config);
      final circle = CircleSeries(center: PlotPoint.zero, radius: '2');
      final ink = await _inkCount((canvas, size) {
        CircleSeriesRenderer().render(
          canvas,
          ctx,
          SampledCircleSeries(
            circle,
            circle.center.literalOffset!,
            double.parse(circle.radius),
          ),
          Colors.red,
        );
      });
      expect(ink, greaterThan(20));
    });

    test('filled circle paints more ink than outline-only', () async {
      final config = _config();
      final ctx = _ctx(config);
      Future<int> ink(bool filled) => _inkCount((canvas, size) {
        final circle = CircleSeries(
          center: PlotPoint.zero,
          radius: '2',
          filled: filled,
        );
        CircleSeriesRenderer().render(
          canvas,
          ctx,
          SampledCircleSeries(
            circle,
            circle.center.literalOffset!,
            double.parse(circle.radius),
          ),
          Colors.red,
        );
      });
      expect(await ink(true), greaterThan(await ink(false)));
    });

    test('arc renders a quarter circle and skips a zero sweep', () async {
      final config = _config();
      final ctx = _ctx(config);
      Future<int> ink(double end) => _inkCount((canvas, size) {
        final arc = ArcSeries(
          center: PlotPoint.zero,
          radius: '2',
          startAngle: '0',
          endAngle: '$end',
        );
        ArcSeriesRenderer().render(
          canvas,
          ctx,
          SampledArcSeries(
            arc,
            arc.center.literalOffset!,
            double.parse(arc.radius),
            0,
            end,
          ),
          Colors.green,
        );
      });
      expect(await ink(math.pi / 2), greaterThan(10));
      expect(await ink(0), 0);
    });

    test('angle renders arms and arc without throwing', () async {
      final config = _config();
      final ctx = _ctx(config);
      final angle = AngleSeries(
        point1: const PlotPoint.at(3, 0),
        vertex: PlotPoint.zero,
        point2: const PlotPoint.at(0, 3),
        radius: '1.5',
      );
      final ink = await _inkCount((canvas, size) {
        AngleSeriesRenderer().render(
          canvas,
          ctx,
          SampledAngleSeries(
            angle,
            angle.point1.literalOffset!,
            angle.vertex.literalOffset!,
            angle.point2.literalOffset!,
            double.parse(angle.radius),
          ),
          Colors.purple,
        );
      });
      expect(ink, greaterThan(10));
    });
  });

  group('log-axis guards', () {
    test(
      'log-axis polygon skips non-positive vertices without crashing',
      () async {
        final config = _config(
          xMin: 1,
          xMax: 100,
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        );
        final ctx = _ctx(config);
        final polygon = PolygonSeries(
          vertices: const [
            PlotPoint.at(-1, 0),
            PlotPoint.at(2, 0),
            PlotPoint.at(3, 2),
          ],
        );
        final ink = await _inkCount((canvas, size) {
          PolygonSeriesRenderer().render(
            canvas,
            ctx,
            SampledPolygonSeries(polygon, [
              for (final v in polygon.vertices) v.literalOffset!,
            ]),
            Colors.orange,
          );
        });
        expect(ink, greaterThan(0));
      },
    );
  });

  group('snapTo', () {
    test('segment snaps to the exact midpoint', () {
      final config = _config();
      final ctx = _ctx(config);
      final segment = SegmentSeries(
        start: const PlotPoint.at(-2, 0),
        end: const PlotPoint.at(2, 0),
      );
      final pointer = Offset(ctx.mapX(0), ctx.mapY(0));
      final result = LineSeriesRenderer().snapTo(
        pointer,
        ctx,
        SampledSegmentSeries(
          segment,
          segment.start.literalOffset!,
          segment.end.literalOffset!,
        ),
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(0, 1e-9));
      expect(result.y, closeTo(0, 1e-9));
      expect(result.pixelDistance, closeTo(0, 1e-9));
    });

    test('line snaps onto the infinite line beyond the defining points', () {
      final config = _config();
      final ctx = _ctx(config);
      final line = LineSeries(
        point1: const PlotPoint.at(-1, -1),
        point2: const PlotPoint.at(1, 1),
      );
      final pointer = Offset(ctx.mapX(3), ctx.mapY(3));
      final result = LineSeriesRenderer().snapTo(
        pointer,
        ctx,
        SampledLineSeries(
          line,
          line.point1.literalOffset!,
          line.point2.literalOffset!,
        ),
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(3, 1e-6));
      expect(result.y, closeTo(3, 1e-6));
    });

    test('ray does not snap behind its origin', () {
      final config = _config();
      final ctx = _ctx(config);
      final ray = RaySeries.fromDirection(
        origin: PlotPoint.zero,
        direction: const Offset(1, 0),
      );
      final behind = Offset(ctx.mapX(-3), ctx.mapY(0));
      final result = LineSeriesRenderer().snapTo(
        behind,
        ctx,
        SampledRaySeries(
          ray,
          ray.origin.literalOffset!,
          ray.through.literalOffset! - ray.origin.literalOffset!,
        ),
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(0, 1e-6));
    });

    test('circle snaps to a point on the circle', () {
      final config = _config();
      final ctx = _ctx(config);
      final circle = CircleSeries(center: PlotPoint.zero, radius: '2');
      final pointer = Offset(ctx.mapX(2), ctx.mapY(0));
      final result = CircleSeriesRenderer().snapTo(
        pointer,
        ctx,
        SampledCircleSeries(
          circle,
          circle.center.literalOffset!,
          double.parse(circle.radius),
        ),
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(2, 1e-6));
      expect(result.y, closeTo(0, 1e-6));
    });

    test('arc snap clamps to its endpoint', () {
      final config = _config();
      final ctx = _ctx(config);
      final arc = ArcSeries(
        center: PlotPoint.zero,
        radius: '2',
        startAngle: '0',
        endAngle: 'pi/2',
      );
      // Pointer on the negative X axis is outside the 0..π/2 sweep.
      final pointer = Offset(ctx.mapX(-2), ctx.mapY(0));
      final result = ArcSeriesRenderer().snapTo(
        pointer,
        ctx,
        SampledArcSeries(
          arc,
          arc.center.literalOffset!,
          double.parse(arc.radius),
          0,
          math.pi / 2,
        ),
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(0, 1e-6));
      expect(result.y, closeTo(2, 1e-6));
    });

    test('polygon snaps to the nearest edge', () {
      final config = _config();
      final ctx = _ctx(config);
      final polygon = PolygonSeries(
        vertices: const [
          PlotPoint.at(0, 0),
          PlotPoint.at(4, 0),
          PlotPoint.at(4, 4),
        ],
        closed: false,
      );
      final pointer = Offset(ctx.mapX(2), ctx.mapY(0));
      final result = PolygonSeriesRenderer().snapTo(
        pointer,
        ctx,
        SampledPolygonSeries(polygon, [
          for (final v in polygon.vertices) v.literalOffset!,
        ]),
      );
      expect(result, isNotNull);
      expect(result!.x, closeTo(2, 1e-6));
      expect(result.y, closeTo(0, 1e-6));
    });

    test('angle snaps to an arm or the arc', () {
      final config = _config();
      final ctx = _ctx(config);
      final angle = AngleSeries(
        point1: const PlotPoint.at(4, 0),
        vertex: PlotPoint.zero,
        point2: const PlotPoint.at(0, 4),
      );
      final pointer = Offset(ctx.mapX(2), ctx.mapY(0));
      final result = AngleSeriesRenderer().snapTo(
        pointer,
        ctx,
        SampledAngleSeries(
          angle,
          angle.point1.literalOffset!,
          angle.vertex.literalOffset!,
          angle.point2.literalOffset!,
          double.parse(angle.radius),
        ),
      );
      expect(result, isNotNull);
      expect(result!.pixelDistance, lessThan(1e-6));
    });
  });

  group('empty / degenerate input', () {
    test('zero-length segment and empty polygon render no ink', () async {
      final config = _config();
      final ctx = _ctx(config);
      final segment = SegmentSeries(start: PlotPoint.zero, end: PlotPoint.zero);
      final polygon = PolygonSeries(vertices: const []);
      expect(
        await _inkCount((canvas, size) {
          LineSeriesRenderer().render(
            canvas,
            ctx,
            SampledSegmentSeries(
              segment,
              segment.start.literalOffset!,
              segment.end.literalOffset!,
            ),
            Colors.black,
          );
        }),
        0,
      );
      expect(
        await _inkCount((canvas, size) {
          PolygonSeriesRenderer().render(
            canvas,
            ctx,
            SampledPolygonSeries(polygon, [
              for (final v in polygon.vertices) v.literalOffset!,
            ]),
            Colors.black,
          );
        }),
        0,
      );
    });

    test('all geometry renderers tolerate a zero-sized canvas', () {
      final config = _config();
      final ctx = _ctx(config, size: Size.zero);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final segment = SegmentSeries(
        start: PlotPoint.zero,
        end: const PlotPoint.at(1, 1),
      );
      final line = LineSeries(
        point1: PlotPoint.zero,
        point2: const PlotPoint.at(1, 1),
      );
      final ray = RaySeries.fromDirection(
        origin: PlotPoint.zero,
        direction: const Offset(1, 1),
      );
      final circle = CircleSeries(center: PlotPoint.zero, radius: '1');
      final arc = ArcSeries(
        center: PlotPoint.zero,
        radius: '1',
        startAngle: '0',
        endAngle: '1',
      );
      final polygon = PolygonSeries(vertices: const [PlotPoint.at(0, 0)]);
      final angle = AngleSeries(
        point1: const PlotPoint.at(1, 0),
        vertex: PlotPoint.zero,
        point2: const PlotPoint.at(0, 1),
      );
      expect(() {
        LineSeriesRenderer().render(
          canvas,
          ctx,
          SampledSegmentSeries(
            segment,
            segment.start.literalOffset!,
            segment.end.literalOffset!,
          ),
          Colors.black,
        );
        LineSeriesRenderer().render(
          canvas,
          ctx,
          SampledLineSeries(
            line,
            line.point1.literalOffset!,
            line.point2.literalOffset!,
          ),
          Colors.black,
        );
        LineSeriesRenderer().render(
          canvas,
          ctx,
          SampledRaySeries(
            ray,
            ray.origin.literalOffset!,
            ray.through.literalOffset! - ray.origin.literalOffset!,
          ),
          Colors.black,
        );
        CircleSeriesRenderer().render(
          canvas,
          ctx,
          SampledCircleSeries(
            circle,
            circle.center.literalOffset!,
            double.parse(circle.radius),
          ),
          Colors.black,
        );
        ArcSeriesRenderer().render(
          canvas,
          ctx,
          SampledArcSeries(
            arc,
            arc.center.literalOffset!,
            double.parse(arc.radius),
            0,
            1,
          ),
          Colors.black,
        );
        PolygonSeriesRenderer().render(
          canvas,
          ctx,
          SampledPolygonSeries(polygon, [
            for (final v in polygon.vertices) v.literalOffset!,
          ]),
          Colors.black,
        );
        AngleSeriesRenderer().render(
          canvas,
          ctx,
          SampledAngleSeries(
            angle,
            angle.point1.literalOffset!,
            angle.vertex.literalOffset!,
            angle.point2.literalOffset!,
            double.parse(angle.radius),
          ),
          Colors.black,
        );
      }, returnsNormally);
      recorder.endRecording();
    });
  });

  group('sampling and registry wiring', () {
    test('sampler passes geometry through without evaluation', () async {
      final config = _config();
      final series = <PlotSeries>[
        SegmentSeries(start: PlotPoint.zero, end: const PlotPoint.at(1, 1)),
        LineSeries(point1: PlotPoint.zero, point2: const PlotPoint.at(1, 1)),
        RaySeries(origin: PlotPoint.zero, through: const PlotPoint.at(1, 1)),
        CircleSeries(center: PlotPoint.zero, radius: '1'),
        EllipseSeries(center: PlotPoint.zero, radiusX: '2', radiusY: '1'),
        RectangleSeries(center: PlotPoint.zero, width: '2', height: '1'),
        ArcSeries(
          center: PlotPoint.zero,
          radius: '1',
          startAngle: '0',
          endAngle: '1',
        ),
        PolygonSeries(vertices: const [PlotPoint.at(0, 0), PlotPoint.at(1, 0)]),
        AngleSeries(
          point1: const PlotPoint.at(1, 0),
          vertex: PlotPoint.zero,
          point2: const PlotPoint.at(0, 1),
        ),
      ];
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(series: series),
          config: config,
          parameters: PlotParameters.empty,
          panZoom: const PanZoom(),
          size: const Size(200, 200),
          revision: 0,
        ),
      );
      expect(frame.series.map((s) => s.runtimeType), [
        SampledSegmentSeries,
        SampledLineSeries,
        SampledRaySeries,
        SampledCircleSeries,
        SampledEllipseSeries,
        SampledRectangleSeries,
        SampledArcSeries,
        SampledPolygonSeries,
        SampledAngleSeries,
      ]);
    });

    test('all geometry types have registered built-in renderers', () {
      final series = <PlotSeries>[
        SegmentSeries(start: PlotPoint.zero, end: const PlotPoint.at(1, 1)),
        LineSeries(point1: PlotPoint.zero, point2: const PlotPoint.at(1, 1)),
        RaySeries(origin: PlotPoint.zero, through: const PlotPoint.at(1, 1)),
        CircleSeries(center: PlotPoint.zero, radius: '1'),
        EllipseSeries(center: PlotPoint.zero, radiusX: '2', radiusY: '1'),
        RectangleSeries(center: PlotPoint.zero, width: '2', height: '1'),
        ArcSeries(
          center: PlotPoint.zero,
          radius: '1',
          startAngle: '0',
          endAngle: '1',
        ),
        PolygonSeries(vertices: const [PlotPoint.at(0, 0)]),
        AngleSeries(
          point1: const PlotPoint.at(1, 0),
          vertex: PlotPoint.zero,
          point2: const PlotPoint.at(0, 1),
        ),
      ];
      for (final s in series) {
        expect(
          SeriesRendererRegistry.rendererFor(s),
          isNotNull,
          reason: 'missing renderer for ${s.runtimeType}',
        );
      }
    });

    test('auto-fit does not run after the ends of lines and rays', () {
      const viewport = vp.ViewportSpec(
        xMin: -5,
        xMax: 5,
        yMin: -5,
        yMax: 5,
        lockAspectRatio: false,
      );
      final fitted = fitSeries([
        LineSeries(
          point1: const PlotPoint.at(-1e12, -1e12),
          point2: const PlotPoint.at(1e12, 1e12),
        ),
        RaySeries.fromDirection(
          origin: PlotPoint.zero,
          direction: const Offset(1, 1e9),
        ),
      ], window: viewport);
      expect(fitted, isNotNull);
      expect(fitted!.xMin.isFinite, isTrue);
      expect(fitted.xMax.isFinite, isTrue);
      expect(fitted.yMin.isFinite, isTrue);
      expect(fitted.yMax.isFinite, isTrue);
      expect(fitted.yMax, lessThan(20));
      expect(fitted.yMin, greaterThan(-20));
    });

    test('auto-fit includes circle, polygon and angle bounds', () {
      const viewport = vp.ViewportSpec(
        xMin: -10,
        xMax: 10,
        yMin: -10,
        yMax: 10,
      );
      final fitted = fitSeries([
        CircleSeries(center: const PlotPoint.at(3, 3), radius: '2'),
        PolygonSeries(
          vertices: const [
            PlotPoint.at(-4, -4),
            PlotPoint.at(-2, -4),
            PlotPoint.at(-3, -1),
          ],
        ),
        AngleSeries(
          point1: const PlotPoint.at(8, 0),
          vertex: PlotPoint.zero,
          point2: const PlotPoint.at(0, 8),
          radius: '1',
        ),
      ], window: viewport);
      expect(fitted, isNotNull);
      expect(fitted!.xMax, greaterThanOrEqualTo(5));
      expect(fitted.yMin, lessThanOrEqualTo(-4));
    });
  });
}
