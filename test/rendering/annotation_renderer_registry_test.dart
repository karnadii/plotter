// Per-plot custom annotation painters (`PlotRenderers.withAnnotation`).

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/annotations/annotation_renderer.dart';

class _CustomAnnotation extends PlotAnnotation {
  const _CustomAnnotation({this.value = 1});

  final double value;

  @override
  List<Object?> get props => [value, color];
}

void main() {
  PlotRenderContext ctxFor(
    List<PlotAnnotation> annotations, {
    PlotRenderers renderers = const PlotRenderers.empty(),
  }) => PlotRenderContext(
    ResolvedConfig(
      viewport: const vp.ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
      annotations: annotations,
      renderers: renderers,
    ),
    const PanZoom(),
    const Size(400, 300),
  );

  void draw(PlotRenderContext ctx) {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    AnnotationRenderer.drawAnnotations(canvas, ctx);
    recorder.endRecording().dispose();
  }

  test('the plot\'s custom painter is invoked for its annotation', () {
    var calls = 0;
    final renderers = const PlotRenderers.empty()
        .withAnnotation<_CustomAnnotation>((canvas, ctx, annotation) {
          calls++;
          expect(annotation.value, 2);
        });

    draw(ctxFor(const [_CustomAnnotation(value: 2)], renderers: renderers));
    expect(calls, 1);
  });

  test('a custom annotation with no painter on the plot is skipped', () {
    var calls = 0;
    // A painter exists on another plot's renderers, not on this one.
    final other = const PlotRenderers.empty().withAnnotation<_CustomAnnotation>(
      (canvas, ctx, annotation) => calls++,
    );
    expect(other.annotations, isNotEmpty);

    draw(ctxFor(const [_CustomAnnotation()]));
    expect(calls, 0);
  });

  test('built-in annotations still render without a custom painter', () {
    // A mix of built-ins plus an unregistered custom kind must not throw.
    draw(
      ctxFor(const [
        PointAnnotation(x: 0, y: 0),
        VerticalLineAnnotation(x: 1),
        HorizontalLineAnnotation(y: 1),
        TextAnnotation(x: 0, y: 0, text: 'hi'),
        LatexAnnotation(x: 0, y: 0, latex: r'x^2'),
        _CustomAnnotation(),
      ]),
    );
  });
}
