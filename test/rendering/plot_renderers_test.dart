// Per-plot renderer overrides and missing-renderer diagnostics.

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/plot_renderers_lookup.dart';
import 'package:plotter/src/rendering/annotations/annotation_renderer.dart';

final class _TestSeries extends PlotSeries {
  _TestSeries() : super(label: 'test');

  @override
  List<Object?> get props => baseProps;

  @override
  String defaultLabel(int index) => 'test';
}

final class _TestRenderer extends SeriesRenderer {
  @override
  void render(
    ui.Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {}
}

final class _TestAnnotation extends PlotAnnotation {
  const _TestAnnotation() : super();
  @override
  List<Object?> get props => const [];
}

void main() {
  group('PlotRenderers', () {
    test('per-plot override wins and falls back to the global registry', () {
      const empty = PlotRenderers.empty();
      final custom = PlotRenderers(series: {_TestSeries: _TestRenderer()});
      expect(empty.rendererFor(FunctionSeries(expression: 'x')), isNotNull);
      expect(custom.rendererFor(_TestSeries()), isA<_TestRenderer>());
      expect(empty, isNot(custom));
    });

    test('unknown series is skipped with a diagnostic', () async {
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [_TestSeries()]),
          config: ResolvedConfig(),
          panZoom: const PanZoom(),
          size: const ui.Size(300, 200),
          revision: 1,
        ),
      );
      expect(frame.series, isEmpty);
      expect(frame.status, PlotSampleStatus.error);
      expect(frame.diagnostic?.cause, PlotFrameFailureCause.missingRenderer);
      expect(frame.diagnostic?.message, contains('_TestSeries'));
    });

    test('per-plot renderer keeps an otherwise invisible series', () async {
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [_TestSeries()]),
          config: ResolvedConfig(
            renderers: PlotRenderers(series: {_TestSeries: _TestRenderer()}),
          ),
          panZoom: const PanZoom(),
          size: const ui.Size(300, 200),
          revision: 1,
        ),
      );
      expect(frame.status, PlotSampleStatus.complete);
      expect(frame.diagnostic, isNull);
      expect(frame.series.single.source, isA<_TestSeries>());
    });

    test('per-plot annotation painter overrides the built-in switch', () {
      var called = false;
      final config = ResolvedConfig(
        annotations: const [_TestAnnotation()],
        renderers: PlotRenderers(
          annotations: {
            _TestAnnotation: (canvas, ctx, annotation) => called = true,
          },
        ),
      );
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const ui.Size(300, 200),
      );
      final recorder = ui.PictureRecorder();
      AnnotationRenderer.drawAnnotations(ui.Canvas(recorder), ctx);
      expect(called, isTrue);
    });

    test('withSeries registers a subtype cleanly and preserves Equatable', () {
      final r = _TestRenderer();
      final a = const PlotRenderers.empty().withSeries<_TestSeries>(r);
      final b = const PlotRenderers.empty().withSeries<_TestSeries>(r);
      expect(a, b);
      expect(a.rendererFor(_TestSeries()), same(r));
    });
  });
}
