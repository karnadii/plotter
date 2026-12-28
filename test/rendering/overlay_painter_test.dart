import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

import '../support/shapes.dart';

/// Paints what follows the pointer over a canvas that shows -5 to 5, and
/// returns whether something is painted around each data point of [at].
Future<List<bool>> _paintedAt(
  List<Offset> at, {
  Offset? crosshair,
  SnapResult? snap,
  bool isDragging = false,
  PoiHit? poi,
  Rect? selection,
  PlotFrame? frame,
  PlotInteraction interaction = const PlotInteraction(),
}) async {
  final ctx = shapeContext();
  final recorder = PictureRecorder();
  InteractiveOverlayPainter(
    config: ctx.config.copyWith(interaction: interaction),
    panZoom: const PanZoom(),
    crosshairPosition: crosshair,
    snapResult: snap,
    isDraggingSnap: isDragging,
    hoveredPoi: poi,
    selectionRect: selection,
    frame: frame,
  ).paint(Canvas(recorder), const Size(400, 400));
  final image = await recorder.endRecording().toImage(400, 400);
  final ByteData bytes = (await image.toByteData())!;
  image.dispose();
  return [
    for (final point in at)
      () {
        final center = ctx.worldToCanvas(point);
        for (var dx = -2; dx <= 2; dx++) {
          for (var dy = -2; dy <= 2; dy++) {
            final x = center.dx.round() + dx;
            final y = center.dy.round() + dy;
            if (bytes.getUint8((y * 400 + x) * 4 + 3) > 0) return true;
          }
        }
        return false;
      }(),
  ];
}

void main() {
  final parabola = FunctionSeries(expression: 'x^2');
  final snap = snapShape(parabola, const Offset(1, 1));
  final frame = PlotFrame(revision: 1, series: [sampleShape(parabola)]);
  final pointer = shapeContext().worldToCanvas(const Offset(1, 1));

  test('a tangent touches the curve at the pointer', () async {
    // It has the slope 2 and reaches 60 pixels each way.
    const onTangent = [Offset(0.5, 0), Offset(1.5, 2)];
    final shown = await _paintedAt(
      onTangent,
      crosshair: pointer,
      snap: snap,
      frame: frame,
      interaction: const PlotInteraction(showTangentOnSnap: true),
    );
    expect(shown, [true, true]);
    final hidden = await _paintedAt(
      onTangent,
      crosshair: pointer,
      snap: snap,
      frame: frame,
    );
    expect(hidden, [false, false]);
  });

  test('the zoom box is filled and stays inside of the plot', () async {
    final ctx = shapeContext();
    final box = Rect.fromPoints(
      ctx.worldToCanvas(const Offset(1, 1)),
      ctx.worldToCanvas(const Offset(9, 4)),
    );
    expect(
      await _paintedAt(const [
        Offset(3, 2),
        Offset(4.9, 3),
        Offset(0, 2),
        Offset(3, 0),
      ], selection: box),
      [true, true, false, false],
    );
  });

  group('at the right edge a label turns to the other side:', () {
    final line = FunctionSeries(expression: '0*x');
    // Next to the point, just above it.
    List<Offset> sides(double x) => [
      Offset(x - 0.6, 0.6),
      Offset(x + 0.6, 0.6),
    ];

    test('the coordinates of a dragged point', () async {
      Future<List<bool>> at(double x) => _paintedAt(
        sides(x),
        crosshair: shapeContext().worldToCanvas(Offset(x, 0)),
        snap: snapShape(line, Offset(x, 0)),
        isDragging: true,
      );
      expect(await at(0), [false, true]);
      expect(await at(4), [true, false]);
    });

    test('the name of a point of interest', () async {
      Future<List<bool>> at(double x) => _paintedAt(
        sides(x),
        frame: PlotFrame(revision: 1, series: [sampleShape(line)]),
        poi: PoiHit(
          point: SampledPoint(x: x, y: 0, valid: true, poiKind: PoiKind.root),
          series: line,
        ),
      );
      expect(await at(0), [false, true]);
      expect(await at(4), [true, false]);
    });
  });
}
