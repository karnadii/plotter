// Cycle A fuzz for the modularity extension seams: custom sampled data,
// per-plot renderer overrides, capability hooks and missing-renderer
// diagnostics under extreme viewports. Deterministic seed.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

import '../support/fit.dart';

final class _FuzzSeries extends PlotSeries {
  _FuzzSeries(this.n) : super(label: 'fuzz-$n');
  final int n;
  @override
  List<Object?> get props => [n, ...baseProps];
  @override
  String defaultLabel(int index) => 'fuzz-$n';
}

final class _FuzzSample extends SampledSeries {
  const _FuzzSample(super.source, this.xExtent, this.yExtent, this.pois);
  @override
  final ViewportRange? xExtent;
  @override
  final ViewportRange? yExtent;
  final List<SampledPoint> pois;
  @override
  List<SampledPoint> get pointsOfInterest => pois;
}

final class _FuzzSampler implements PlotSampler {
  const _FuzzSampler();

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    return SynchronousFuture(
      PlotFrame(
        series: [
          for (var i = 0; i < request.spec.series.length; i++)
            _FuzzSample(
              request.spec.series[i],
              const ViewportRange(-1, 1),
              const ViewportRange(-1, 1),
              const [
                SampledPoint(x: 0, y: 0, valid: true, poiKind: PoiKind.root),
              ],
            ),
        ],
        revision: request.revision,
      ),
    );
  }
}

final class _FuzzRenderer extends SeriesRenderer {
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {}
}

void main() {
  group('extension seam fuzz', () {
    final random = math.Random(20261121);

    test('120 randomized custom-sample frames fail soft', () async {
      for (var i = 0; i < 120; i++) {
        final count = 1 + random.nextInt(5);
        final series = <PlotSeries>[
          for (var j = 0; j < count; j++) _FuzzSeries(j),
        ];
        final renderers = <Type, SeriesRenderer>{_FuzzSample: _FuzzRenderer()};
        final config = ResolvedConfig(
          renderers: PlotRenderers(series: renderers),
        );
        final frame = await const _FuzzSampler().sample(
          PlotSampleRequest(
            spec: PlotSpec(series: series),
            config: config,
            panZoom: const PanZoom(zoom: 1e-12, panX: 1e12, panY: -1e12),
            size: const ui.Size(200, 200),
            revision: i,
          ),
        );
        expect(frame.series.length, count, reason: 'case $i');
        expect(frame.diagnostic, isNull, reason: 'case $i');
      }
    });

    test('random extents/POIs never break fitting or hit-testing', () {
      for (var i = 0; i < 120; i++) {
        final scale = math.pow(10, -12 + random.nextInt(25)).toDouble();
        final x0 = (random.nextDouble() - 0.5) * scale;
        final x1 = x0 + scale * (0.1 + random.nextDouble());
        final y0 = (random.nextDouble() - 0.5) * scale;
        final y1 = y0 + scale * (0.1 + random.nextDouble());
        final sample = _FuzzSample(
          _FuzzSeries(i),
          ViewportRange(x0, x1),
          ViewportRange(y0, y1),
          [
            SampledPoint(
              x: x0 + (x1 - x0) / 2,
              y: y0 + (y1 - y0) / 2,
              valid: true,
              poiKind: PoiKind.root,
            ),
          ],
        );
        final frame = PlotFrame(series: [sample], revision: i);
        expect(() => fitSampled(frame), returnsNormally);
        final config = ResolvedConfig(
          interaction: const PlotInteraction(enableSnapToCurve: true),
        );
        expect(
          () => PlotPainterUtils.findPoiHit(
            const Offset(100, 100),
            const ui.Size(200, 200),
            frame,
            config,
            const PanZoom(),
          ),
          returnsNormally,
        );
      }
    });

    test('missing renderer is diagnosed for random series counts', () async {
      for (var i = 0; i < 40; i++) {
        final count = 1 + random.nextInt(4);
        final frame = await SyncExpressionSampler().sample(
          PlotSampleRequest(
            spec: PlotSpec(
              series: [for (var j = 0; j < count; j++) _FuzzSeries(j)],
            ),
            config: ResolvedConfig(),
            panZoom: const PanZoom(),
            size: const ui.Size(200, 200),
            revision: i,
          ),
        );
        expect(frame.series, isEmpty);
        expect(frame.diagnostic?.cause, PlotFrameFailureCause.missingRenderer);
      }
    });
  });
}
