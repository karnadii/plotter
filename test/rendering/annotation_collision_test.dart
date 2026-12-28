import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

/// Renders a frame via [StaticPlotPainter] with the given
/// [annotations] and [style], then counts non-background pixels.
/// Used by the collision tests to compare "with overlap skipping"
/// vs "without".
Future<int> _renderAndCount(
  List<PlotAnnotation> annotations,
  PlotTheme style,
) async {
  final config = ResolvedConfig(
    viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
    annotations: annotations,
    theme: style,
  );
  // No series — the annotation renderer doesn't depend on them
  // and the test runs faster / more focused without them.
  final frame = PlotFrame(revision: 0, series: const []);
  const size = Size(400, 300);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  // Production composes ChromePlotPainter underneath the series painter;
  // the collision counter treats the background color as "empty", so the
  // chrome layer must be painted here too.
  ChromePlotPainter(
    config: config,
    panZoom: const PanZoom(),
  ).paint(canvas, size);
  StaticPlotPainter(
    frame: frame,
    config: config,
    panZoom: const PanZoom(),
  ).paint(canvas, size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  addTearDown(image.dispose);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final bytes = byteData!.buffer.asUint8List();
  int nonBackground = 0;
  for (int i = 0; i < bytes.length; i += 4) {
    final r = bytes[i];
    final g = bytes[i + 1];
    final b = bytes[i + 2];
    if (r < 240 || g < 240 || b < 240) nonBackground++;
  }
  return nonBackground;
}

void main() {
  group('AnnotationRenderer label collision avoidance', () {
    test('two overlapping point labels: the second is suppressed', () async {
      // Two point annotations at almost the same world position
      // — their label rects are guaranteed to overlap.
      final on = PlotTheme.light();
      final off = on.copyWith(skipOverlappingAnnotationLabels: false);
      const annotations = [
        PointAnnotation(x: -2.0, y: 5, label: 'A', color: Color(0xFFFF0000)),
        PointAnnotation(x: -2.05, y: 5, label: 'B', color: Color(0xFF0000FF)),
      ];
      final withSkip = await _renderAndCount(annotations, on);
      final withoutSkip = await _renderAndCount(annotations, off);
      // ignore: avoid_print
      print('DEBUG: withSkip=$withSkip withoutSkip=$withoutSkip');
      // With overlap skipping, the second label is dropped —
      // so the non-background pixel count must be strictly less
      // than the unskipped version.
      expect(
        withSkip,
        lessThan(withoutSkip),
        reason: 'collision avoidance should reduce painted pixels',
      );
    });

    test('non-overlapping labels are all drawn', () async {
      final on = PlotTheme.light();
      const annotations = [
        PointAnnotation(x: -8, y: 8, label: 'A', color: Color(0xFFFF0000)),
        PointAnnotation(x: 8, y: -8, label: 'B', color: Color(0xFF0000FF)),
        PointAnnotation(x: -8, y: -8, label: 'C', color: Color(0xFF00AA00)),
      ];
      // Baseline: no annotations.
      await _renderAndCount(const [], on);
      final withSkip = await _renderAndCount(annotations, on);
      final off = on.copyWith(skipOverlappingAnnotationLabels: false);
      final withoutSkip = await _renderAndCount(annotations, off);
      // Three non-overlapping labels: skip is a no-op, so the
      // pixel counts should be (very nearly) equal.
      expect(
        (withSkip - withoutSkip).abs(),
        lessThan(20),
        reason: 'non-overlapping labels must all be drawn',
      );
    });

    test('overlap between a point label and a vertical-line label', () async {
      // A vertical line at x=2 and a point near (2, 0) — the
      // line's label sits at the top-left of the data rect and
      // the point's label sits directly above the point. Pick
      // positions that put both labels in the same band near the
      // top of the chart.
      final on = PlotTheme.light();
      final off = on.copyWith(skipOverlappingAnnotationLabels: false);
      const annotations = [
        VerticalLineAnnotation(x: 2, label: 'L', color: Color(0xFFFF0000)),
        PointAnnotation(x: 2, y: 9, label: 'L', color: Color(0xFF0000FF)),
      ];
      final withSkip = await _renderAndCount(annotations, on);
      final withoutSkip = await _renderAndCount(annotations, off);
      expect(
        withSkip,
        lessThan(withoutSkip),
        reason: 'point and line labels in the same band must dedupe',
      );
    });

    test(
      'TextAnnotation mark is never suppressed by collision avoidance',
      () async {
        // TextAnnotation.text IS the mark (no separate `label`), so it
        // must always be drawn even when it overlaps a previously drawn
        // label. The wide text guarantees rect overlap with the line
        // label, so a buggy suppression would shrink the pixel count.
        final on = PlotTheme.light();
        final off = on.copyWith(skipOverlappingAnnotationLabels: false);
        const annotations = [
          VerticalLineAnnotation(x: 2, label: 'L', color: Color(0xFFFF0000)),
          TextAnnotation(
            x: 2,
            y: 9,
            text: 'TTTTTTTTTT',
            color: Color(0xFF0000FF),
          ),
        ];
        final withSkip = await _renderAndCount(annotations, on);
        final withoutSkip = await _renderAndCount(annotations, off);
        expect(
          (withSkip - withoutSkip).abs(),
          lessThan(20),
          reason: 'TextAnnotation text is a mark and must never be suppressed',
        );
      },
    );
  });
}
