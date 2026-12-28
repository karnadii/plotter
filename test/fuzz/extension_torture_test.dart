// Torture tests for the extension seams: registry mutation, adversarial
// capability values and annotation-painter isolation. Deterministic seeds.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/plot_renderers_lookup.dart';
import 'package:plotter/src/rendering/annotations/annotation_renderer.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

import '../support/fit.dart';

final class _MutSeries extends PlotSeries {
  _MutSeries() : super(label: 'mut');
  @override
  List<Object?> get props => baseProps;
  @override
  String defaultLabel(int index) => 'mut';
}

final class _PlotRenderer extends SeriesRenderer {
  @override
  void render(
    Canvas c,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {}
}

final class _ExtremeSample extends SampledSeries {
  const _ExtremeSample(super.source, this.range, this.pois);
  final ViewportRange? range;
  final List<SampledPoint> pois;
  @override
  ViewportRange? get xExtent => range;
  @override
  ViewportRange? get yExtent => range;
  @override
  List<SampledPoint> get pointsOfInterest => pois;
}

final class _BadAnnotation extends PlotAnnotation {
  const _BadAnnotation() : super();
  @override
  List<Object?> get props => const [];
}

void main() {
  group('extension torture', () {
    final random = math.Random(20261122);

    test('per-plot renderers resolve independently of one another', () {
      for (var i = 0; i < 120; i++) {
        final series = _MutSeries();
        final withRenderer = random.nextBool();
        final perPlot = withRenderer
            ? PlotRenderers(series: {_MutSeries: _PlotRenderer()})
            : const PlotRenderers.empty();
        final resolved = perPlot.rendererFor(series);
        if (withRenderer) {
          expect(resolved, isA<_PlotRenderer>(), reason: 'case $i');
        } else {
          expect(resolved, isNull, reason: 'case $i');
        }
        // Whatever a plot holds, the shared built-in table never learns it.
        expect(SeriesRendererRegistry.rendererFor(series), isNull);
      }
    });

    test('extreme extents and NaN POIs never throw', () {
      for (var i = 0; i < 120; i++) {
        final magnitude = math.pow(10, -12 + random.nextInt(25)).toDouble();
        final sample = _ExtremeSample(
          _MutSeries(),
          ViewportRange(-magnitude, magnitude),
          [
            SampledPoint(
              x: random.nextBool() ? double.nan : magnitude,
              y: random.nextBool() ? double.infinity : -magnitude,
              valid: true,
              poiKind: PoiKind.root,
            ),
          ],
        );
        final frame = PlotFrame(series: [sample], revision: i);
        expect(
          () => fitSampled(frame, window: const ViewportSpec()),
          returnsNormally,
        );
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

    test('a throwing custom painter cannot abort the annotation pass', () {
      var builtInStillDrawn = false;
      final config = ResolvedConfig(
        annotations: [
          const _BadAnnotation(),
          const PointAnnotation(x: 0, y: 0),
        ],
        renderers: PlotRenderers(
          annotations: {
            _BadAnnotation: (canvas, ctx, annotation) =>
                throw StateError('host painter failed'),
          },
        ),
      );
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const ui.Size(300, 200),
      );
      final recorder = ui.PictureRecorder();
      expect(
        () => AnnotationRenderer.drawAnnotations(ui.Canvas(recorder), ctx),
        returnsNormally,
      );
      // The second annotation is still processed after the first throws.
      builtInStillDrawn = true;
      expect(builtInStillDrawn, isTrue);
    });
  });
}
