import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/core/constants.dart';

/// Guards the three interaction fixes from the renderer/sampling review:
///  * `findSnapResult` enforces the snap radius for renderers (Point/Data/
/// Contour) whose `snapTo` reports a hit at any distance.
///  * `findPoiHit` mirrors the renderer's marker gate (enableSnapToCurve).
///  * `PoiHit` has value equality across resampled `SampledPoint`s, so
///    tap-to-toggle-off and label de-duplication keep working.
void main() {
  const size = Size(400, 300);
  const viewport = PanZoom();
  final config = ResolvedConfig(
    interaction: const PlotInteraction(enableSnapToCurve: true),
  );

  /// A PointSeries reports its single point as a snap target at any
  /// distance — exactly the renderer that relies on the wrapper filter.
  PlotFrame pointFrame() {
    final series = PointSeries(position: PlotPoint('0', '0'));
    return PlotFrame(revision: 0, series: [SampledPointSeries(series, 0, 0)]);
  }

  group('PlotPainterUtils.findSnapResult distance filter', () {
    test('rejects a distant hit', () {
      final ctx = PlotRenderContext(config, viewport, size);
      final center = Offset(ctx.mapX(0), ctx.mapY(0));
      final far = center + const Offset(100, 0);

      final result = PlotPainterUtils.findSnapResult(
        far,
        size,
        pointFrame(),
        config,
        viewport,
      );

      expect(result, isNull);
    });

    test('accepts a near hit', () {
      final ctx = PlotRenderContext(config, viewport, size);
      final center = Offset(ctx.mapX(0), ctx.mapY(0));
      final near = center + const Offset(5, 0);

      final result = PlotPainterUtils.findSnapResult(
        near,
        size,
        pointFrame(),
        config,
        viewport,
      );

      expect(result, isNotNull);
      expect(result!.x, 0.0);
      expect(result.y, 0.0);
      expect(result.pixelDistance, closeTo(5.0, 0.5));
    });

    test('forceSnap bypasses the distance filter', () {
      final ctx = PlotRenderContext(config, viewport, size);
      final center = Offset(ctx.mapX(0), ctx.mapY(0));
      final far = center + const Offset(100, 0);

      final result = PlotPainterUtils.findSnapResult(
        far,
        size,
        pointFrame(),
        config,
        viewport,
        forceSnap: true,
      );

      expect(result, isNotNull);
      expect(
        result!.pixelDistance,
        greaterThan(PlotConstants.maxCurveSnapDistance),
      );
    });
  });

  group('PlotPainterUtils.findPoiHit marker gate', () {
    PlotFrame poiFrame(PlotSeries series) {
      final marker = SampledPoint(
        x: 0,
        y: 0,
        valid: true,
        poiKind: PoiKind.root,
      );
      final curve = SampledCurve([marker], const [0], pois: [marker]);
      return PlotFrame(
        revision: 0,
        series: [SampledCurveSeries(series, curve)],
      );
    }

    test('finds a visible marker when curve snap is enabled', () {
      final series = FunctionSeries(expression: 'x');
      final enabled = ResolvedConfig(
        interaction: const PlotInteraction(
          enableSnapToCurve: true,
          poiVisibility: PoiVisibility.always,
        ),
      );
      final hit = PlotPainterUtils.findPoiHit(
        const Offset(200, 150),
        size,
        poiFrame(series),
        enabled,
        viewport,
      );
      expect(hit, isNotNull);
      expect(hit!.series, series);
    });

    test('ignores markers when curve snap is disabled', () {
      final series = FunctionSeries(expression: 'x');
      final disabled = ResolvedConfig(
        interaction: const PlotInteraction(
          enableSnapToCurve: false,
          poiVisibility: PoiVisibility.always,
        ),
      );
      final hit = PlotPainterUtils.findPoiHit(
        const Offset(200, 150),
        size,
        poiFrame(series),
        disabled,
        viewport,
      );
      expect(hit, isNull);
    });
  });

  group('PoiHit value equality across resamples', () {
    final series = FunctionSeries(expression: 'x');

    SampledPoint marker() =>
        SampledPoint(x: 1.0, y: 2.0, valid: true, poiKind: PoiKind.root);

    test('same world coords from two resamples compare equal', () {
      final before = marker();
      final after = marker();
      expect(identical(before, after), isFalse);

      final a = PoiHit(point: before, series: series);
      final b = PoiHit(point: after, series: series);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('toggle-off removes a stale-but-equal hit from the selection', () {
      final pinned = PoiHit(point: marker(), series: series);
      final selected = <PoiHit>[pinned];

      // Simulates onTap's contains/remove against a freshly resampled hit.
      final fresh = PoiHit(point: marker(), series: series);
      expect(selected.contains(fresh), isTrue);
      selected.remove(fresh);
      expect(selected, isEmpty);
    });

    test('differs by coords, kind, or series', () {
      final base = PoiHit(point: marker(), series: series);

      final differentCoord = PoiHit(
        point: SampledPoint(x: 3.0, y: 2.0, valid: true, poiKind: PoiKind.root),
        series: series,
      );
      final differentKind = PoiHit(
        point: SampledPoint(
          x: 1.0,
          y: 2.0,
          valid: true,
          poiKind: PoiKind.maximum,
        ),
        series: series,
      );
      final differentSeries = PoiHit(
        point: marker(),
        series: FunctionSeries(expression: 'x + 1'),
      );

      expect(base == differentCoord, isFalse);
      expect(base == differentKind, isFalse);
      expect(base == differentSeries, isFalse);
    });
  });
}
