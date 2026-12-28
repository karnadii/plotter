import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/series_renderers/text_series_renderer.dart';

/// Regression test for the canvas/widget double-render bug:
/// `TextSeriesRenderer.render` was painting the raw text via
/// `TextPainter` even when the series had opted into the widget path,
/// so the LaTeX source string bled through under the (sometimes
/// loading-state-empty) widget overlay. Fixed by short-circuiting
/// the canvas path when `widgetOverlay` is true.
///
/// Plain `test(...)` (not `testWidgets`) because we're only
/// driving a `PictureRecorder` — there is no widget tree to pump
/// and the previous `testWidgets` version hung when `toByteData`
/// ran outside the fake-async zone.
void main() {
  group('TextSeriesRenderer skips canvas when widgetOverlay is set', () {
    Future<int> darkPixelCount(TextSeries series, PlotRenderContext ctx) async {
      const size = Size(400, 300);
      final frame = PlotFrame(
        revision: 0,
        series: [SampledTextSeries(series, x: 0, y: 0)],
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const TextSeriesRenderer().render(
        canvas,
        ctx,
        frame.series.first,
        Colors.black,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      int drawn = 0;
      for (int i = 0; i < bytes.length; i += 4) {
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        final a = bytes[i + 3];
        // Skip fully-transparent pixels (alpha == 0). Without this
        // gate, transparent pixels with rgb=0,0,0 would count as
        // "dark" and a 0-draw canvas would still report 120000.
        if (a == 0) continue;
        if (r < 240 && g < 240 && b < 240) drawn++;
      }
      return drawn;
    }

    test(
      'plain series paints text; widgetOverlay series paints nothing',
      () async {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
        );
        final viewport = const PanZoom();
        final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

        final plain = TextSeries(text: 'PLAIN', position: PlotPoint('0', '0'));
        final widgetText = TextSeries(
          text: 'WIDGET',
          position: PlotPoint('0', '0'),
          widgetOverlay: true,
        );

        final plainDark = await darkPixelCount(plain, ctx);
        final widgetDark = await darkPixelCount(widgetText, ctx);

        expect(
          plainDark,
          greaterThan(0),
          reason: 'plain text should produce some pixels',
        );
        expect(
          widgetDark,
          0,
          reason: 'widgetOverlay path must skip canvas text',
        );
      },
    );
  });
}
