// The regular-polygon factory and
// configurable arrowheads. (Segments, rays, circles and arcs are the analytic
// series; DataSeries only draws literal point lists.)

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/painters/plot_painter.dart';

void main() {
  group('PolygonSeries.regular', () {
    test('produces the requested vertices and closes', () {
      final s = PolygonSeries.regular(
        center: PlotPoint.zero,
        radius: '2',
        sides: 6,
      );
      expect(s.vertices, hasLength(6));
      expect(s.closed, isTrue);
      final points = [
        for (final v in s.vertices) Offset(v.xLiteral!, v.yLiteral!),
      ];
      for (final p in points) {
        expect(p.distance, closeTo(2, 1e-9));
      }
      expect(
        (points.first - points[1]).distance,
        closeTo(2, 1e-9),
        reason: 'hexagon side equals radius',
      );
    });

    test('rotation turns the first vertex counter-clockwise', () {
      final s = PolygonSeries.regular(
        center: const PlotPoint.at(1, 1),
        radius: '1',
        sides: 4,
        rotation: '${3.141592653589793 / 2}',
      );
      expect(s.vertices.first.xLiteral, closeTo(1, 1e-9));
      expect(s.vertices.first.yLiteral, closeTo(2, 1e-9));
    });

    test('rejects fewer than three sides and a bad radius', () {
      expect(
        () => PolygonSeries.regular(
          center: PlotPoint.zero,
          radius: '1',
          sides: 2,
        ),
        throwsArgumentError,
      );
      for (final bad in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          () => PolygonSeries.regular(
            center: PlotPoint.zero,
            radius: '$bad',
            sides: 5,
          ),
          throwsArgumentError,
          reason: 'radius $bad',
        );
      }
    });

    test('arrows is a style field and survives copyWith', () {
      const style = SeriesStyle(arrows: ArrowDirection.positive);
      expect(style.arrows, ArrowDirection.positive);
      expect(style.copyWith().arrows, ArrowDirection.positive);
      expect(
        style.copyWith(arrows: ArrowDirection.none).arrows,
        ArrowDirection.none,
      );
      expect(const SeriesStyle().arrows, ArrowDirection.none);
    });

    test('a ray with arrowheads renders without throwing', () {
      final viewport = const vp.ViewportSpec(
        xMin: -3,
        xMax: 3,
        yMin: -3,
        yMax: 3,
      );
      final config = ResolvedConfig().copyWith(viewport: viewport);
      const size = Size(200, 200);
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final series = DataSeries(
        data: const [Offset.zero, Offset(2, 0)],
        style: const SeriesStyle(
          arrows: ArrowDirection.positive,
          color: Color(0xFF00FF00),
        ),
      );
      final sampled = SampledDataSeries(series, series.data);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      PlotPainterUtils.rendererFor(series)!
          .render(canvas, ctx, sampled, const Color(0xFF00FF00));
      expect(recorder.endRecording(), isNotNull);
    });
  });
}
