// SampledSeries capability hooks let host samples join engine passes
// that used to be closed over built-in types.

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

import '../support/fit.dart';

final class _HostSample extends SampledSeries {
  const _HostSample(super.source);

  @override
  ViewportRange? get xExtent => const ViewportRange(-3, 4);

  @override
  ViewportRange? get yExtent => const ViewportRange(-2, 5);

  @override
  List<SampledPoint> get pointsOfInterest => const [
    SampledPoint(x: 1, y: 2, valid: true, poiKind: PoiKind.root),
  ];
}

final class _HostSeries extends PlotSeries {
  _HostSeries() : super(label: 'host');
  @override
  List<Object?> get props => baseProps;
  @override
  String defaultLabel(int index) => 'host';
}

void main() {
  group('SampledSeries capability hooks', () {
    test('defaults contribute nothing', () {
      final plain = SampledRawSeries(_HostSeries());
      expect(plain.xExtent, isNull);
      expect(plain.yExtent, isNull);
      expect(plain.pointsOfInterest, isEmpty);
    });

    test('a host extent participates in frame fitting', () {
      final frame = PlotFrame(
        series: [_HostSample(_HostSeries())],
        revision: 1,
      );
      final fit = fitSampled(frame, window: const ViewportSpec());
      expect(fit, isNotNull);
      // 10% padding around the contributed extent.
      expect(fit!.xMin, closeTo(-3.7, 1e-9));
      expect(fit.xMax, closeTo(4.7, 1e-9));
      expect(fit.yMin, closeTo(-2.7, 1e-9));
      expect(fit.yMax, closeTo(5.7, 1e-9));
    });

    test('a host POI is reachable through findPoiHit', () {
      final config = ResolvedConfig(
        interaction: const PlotInteraction(
          poiVisibility: PoiVisibility.always,
          enableSnapToCurve: true,
        ),
      );
      final frame = PlotFrame(
        series: [_HostSample(_HostSeries())],
        revision: 1,
      );
      const viewport = PanZoom();
      final ctx = PlotRenderContext(config, viewport, const ui.Size(300, 200));
      final poi = PlotPainterUtils.findPoiHit(
        Offset(ctx.mapX(1), ctx.mapY(2)),
        const ui.Size(300, 200),
        frame,
        config,
        viewport,
      );
      expect(poi, isNotNull);
      expect(poi!.point.poiKind, PoiKind.root);
      expect(poi.series, isA<_HostSeries>());
    });
  });
}
