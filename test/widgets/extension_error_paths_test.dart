// Cycle B — cover the remaining error/dashed branches in the extension-facing
// chrome and annotation painters.

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/annotations/annotation_renderer.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';

final class _ThrowingGrid extends GridChromeRenderer {
  const _ThrowingGrid() : super();
  @override
  void render(ui.Canvas canvas, PlotRenderContext context) =>
      throw StateError('chrome failed');
}

final class _GlobalBadAnnotation extends PlotAnnotation {
  const _GlobalBadAnnotation() : super();
  @override
  List<Object?> get props => const [];
}

void main() {
  group('extension error paths', () {
    test('throwing chrome renderer is reported, not rethrown', () {
      final config = ResolvedConfig(
        renderers: PlotRenderers(
          chrome: {ChromeLayer.grid: const _ThrowingGrid()},
        ),
      );
      final recorder = ui.PictureRecorder();
      expect(
        () =>
            ChromePlotPainter(config: config)
                .paint(ui.Canvas(recorder), const ui.Size(300, 200)),
        returnsNormally,
      );
      expect(recorder.endRecording(), isNotNull);
    });

    test('debugOnPaint tap is invoked', () {
      var calls = 0;
      ChromePlotPainter.debugOnPaint = () => calls++;
      addTearDown(() => ChromePlotPainter.debugOnPaint = null);
      final recorder = ui.PictureRecorder();
      ChromePlotPainter(config: ResolvedConfig())
          .paint(ui.Canvas(recorder), const ui.Size(100, 100));
      expect(calls, 1);
    });

    test('a throwing per-plot painter is isolated', () {
      final config = ResolvedConfig(
        annotations: const [_GlobalBadAnnotation()],
        renderers: const PlotRenderers.empty()
            .withAnnotation<_GlobalBadAnnotation>(
              (canvas, ctx, annotation) => throw StateError('bad painter'),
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
    });

    test('dashed and labelled axis annotations paint', () {
      final config = ResolvedConfig(
        annotations: const [
          VerticalLineAnnotation(x: 1, dashPattern: [3, 3], label: 'v'),
          HorizontalLineAnnotation(y: 1, dashPattern: [3, 3], label: 'h'),
        ],
      );
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const ui.Size(300, 200),
      );
      final recorder = ui.PictureRecorder();
      AnnotationRenderer.drawAnnotations(ui.Canvas(recorder), ctx);
      expect(recorder.endRecording(), isNotNull);
    });
  });
}
