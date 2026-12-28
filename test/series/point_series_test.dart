// Label visibility / orientation and drag metadata for PointSeries.

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/point_series_renderer.dart';

Future<int> _paintedPixels(PointSeries series) async {
  const size = ui.Size(300, 200);
  final config = ResolvedConfig(
    viewport: const vp.ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
  );
  final ctx = PlotRenderContext(config, const PanZoom(), size);
  final recorder = ui.PictureRecorder();
  PointSeriesRenderer().render(
    ui.Canvas(recorder),
    ctx,
    SampledPointSeries(series, 0, 0),
    const ui.Color(0xFF00FF00),
  );
  final image = await recorder.endRecording().toImage(300, 200);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  var count = 0;
  for (var i = 3; i < bytes!.lengthInBytes; i += 4) {
    if (bytes.getUint8(i) > 0) count++;
  }
  return count;
}

void main() {
  group('PointSeries metadata', () {
    test('defaults are static with no label', () {
      final series = PointSeries(position: PlotPoint('a', 'b'));
      expect(series.showLabel, isFalse);
      expect(series.labelAnchor, LabelAnchor.above);
      expect(series.dragMode, isNull);
      expect(series.toDraggablePoint(), isNull);
    });

    test('props include every new field', () {
      final plain = PointSeries(position: PlotPoint('a', 'b'));
      final styled = PointSeries(
        position: PlotPoint('a', 'b'),
        showLabel: true,
        labelAnchor: LabelAnchor.right,
        dragMode: DragMode.vertical,
        xParam: 'a',
        yParam: 'b',
      );
      expect(plain, isNot(styled));
      expect(plain.props.length, 13);
    });

    test('copyWith round-trips and clears nullable fields', () {
      final styled = PointSeries(
        position: PlotPoint('a', 'b'),
        showLabel: true,
        labelAnchor: LabelAnchor.below,
        dragMode: DragMode.horizontal,
        xParam: 'a',
        yParam: 'b',
      );
      expect(styled.copyWith(), styled);
      final cleared = styled.copyWith(
        clearDragMode: true,
        clearXParam: true,
        clearYParam: true,
      );
      expect(cleared.dragMode, isNull);
      expect(cleared.xParam, isNull);
      expect(cleared.yParam, isNull);
      expect(cleared.showLabel, isTrue);
      expect(cleared.labelAnchor, LabelAnchor.below);
    });

    test('toDraggablePoint bridges to the existing interaction model', () {
      final point = PointSeries(
        position: PlotPoint('a', 'b'),
        label: 'A',
        labelAnchor: LabelAnchor.left,
        dragMode: DragMode.alongSeries,
        xParam: 'a',
        yParam: 'b',
      );
      final draggable = point.toDraggablePoint()!;
      expect(draggable.xParam, 'a');
      expect(draggable.yParam, 'b');
      expect(draggable.dragMode, DragMode.alongSeries);
      expect(draggable.labelAnchor, LabelAnchor.left);
      expect(draggable.label, 'A');

      final missing = PointSeries(
        position: PlotPoint('a', 'b'),
        dragMode: DragMode.free,
      );
      expect(missing.toDraggablePoint, throwsArgumentError);
    });

    test('renderer paints a label only when requested', () async {
      final plain = PointSeries(position: PlotPoint('a', 'b'));
      final labelled = PointSeries(
        position: PlotPoint('a', 'b'),
        label: 'A',
        showLabel: true,
      );
      final plainPixels = await _paintedPixels(plain);
      final labelledPixels = await _paintedPixels(labelled);
      expect(plainPixels, greaterThan(0));
      expect(labelledPixels, greaterThan(plainPixels));
    });
  });
}
