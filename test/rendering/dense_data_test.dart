import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/drawing/dense_line.dart';
import 'package:plotter/src/rendering/drawing/point_shape_painter.dart';

import '../support/shapes.dart';

const _size = 400;

Future<ByteData> _picture(void Function(Canvas canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final image = await recorder.endRecording().toImage(_size, _size);
  final bytes = await image.toByteData();
  image.dispose();
  return bytes!;
}

int _alpha(ByteData bytes, int x, int y) =>
    bytes.getUint8((y * _size + x) * 4 + 3);

void main() {
  final random = math.Random(4);
  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  Path dense(Iterable<Offset?> points, {double left = 0, double right = 400}) {
    final builder = DenseLineBuilder(left: left, right: right);
    for (final point in points) {
      if (point == null) {
        builder.endPiece();
      } else {
        builder.add(point.dx, point.dy);
      }
    }
    return (builder..endPiece()).path;
  }

  group('A line with 50,000 points', () {
    final noisy = [
      for (var i = 0; i < 50000; i++)
        Offset(
          i / 125,
          200 + 80 * math.sin(i / 4000) + 20 * random.nextDouble(),
        ),
    ];

    test('covers the same pixels', () async {
      final full = await _picture(
        (canvas) => canvas.drawPath(Path()..addPolygon(noisy, false), stroke),
      );
      final short = await _picture(
        (canvas) => canvas.drawPath(dense(noisy), stroke),
      );
      var different = 0;
      for (var y = 0; y < _size; y++) {
        for (var x = 0; x < _size; x++) {
          if ((_alpha(full, x, y) - _alpha(short, x, y)).abs() > 64) {
            different++;
          }
        }
      }
      expect(different, lessThan(400));
    });

    test('is a fraction as long to draw', () {
      double lengthOf(Path path) => path.computeMetrics().fold(
        0,
        (length, metric) => length + metric.length,
      );
      final all = Path()..addPolygon(noisy, false);
      expect(lengthOf(dense(noisy)), lessThan(lengthOf(all) / 5));
      expect(dense(noisy).getBounds().top, all.getBounds().top);
      expect(dense(noisy).getBounds().bottom, all.getBounds().bottom);
    });

    test('looks the same after a drag', () {
      final moved = [for (final point in noisy) point + const Offset(3.3, 0)];
      final unlimited = dense(
        noisy,
        left: double.negativeInfinity,
        right: double.infinity,
      );
      final after = dense(
        moved,
        left: double.negativeInfinity,
        right: double.infinity,
      );
      expect(
        after.computeMetrics().single.length,
        closeTo(unlimited.computeMetrics().single.length, 20),
      );
    });
  });

  test('a peak inside one pixel stays, and so does a gap', () {
    final path = dense([
      const Offset(10, 100),
      const Offset(10.1, 100),
      const Offset(10.2, 5),
      const Offset(10.3, 180),
      const Offset(10.4, 100),
      null,
      const Offset(50, 100),
      const Offset(90, 100),
    ]);
    expect(path.getBounds(), const Rect.fromLTRB(10, 5, 90, 180));
    expect(path.computeMetrics().map((metric) => metric.length).toList(), [
      closeTo(95 + 175 + 80, 0.1),
      40,
    ]);
  });

  test('what lies beside the canvas becomes a few points', () {
    final path = dense([
      for (var i = 0; i <= 10000; i++) Offset(-5000 + i.toDouble(), i % 7),
    ]);
    // 401 pixels of the zigzag and a straight way on both sides.
    expect(path.getBounds().left, -5000);
    expect(path.getBounds().right, 5000);
    expect(path.computeMetrics().single.length, lessThan(13000));
  });

  testWidgets('data with more points than pixels fill the same area', (
    tester,
  ) async {
    final colors = await tester.runAsync(() async {
      final series = DataSeries(
        data: [for (var i = 0; i <= 20000; i++) Offset(i / 5000, 2)],
        showPoints: false,
        showLines: true,
        filled: true,
        closed: true,
        color: Colors.black,
      );
      return inkAt(series, const Offset(2, 2));
    });
    expect(colors, greaterThan(0));
  });

  group('Markers', () {
    test('are drawn at their places, and only near the canvas', () async {
      final bytes = await _picture(
        (canvas) => drawDots(
          canvas,
          Float32List.fromList([50, 60, 200, 300]),
          5,
          Paint(),
        ),
      );
      expect(_alpha(bytes, 50, 60), 255);
      expect(_alpha(bytes, 200, 300), 255);
      expect(_alpha(bytes, 47, 60), 255);
      expect(_alpha(bytes, 57, 60), 0);
      expect(_alpha(bytes, 54, 64), lessThan(255));
    });

    test('a see-through plus has one shade', () async {
      final bytes = await _picture(
        (canvas) => drawPointShape(
          canvas,
          const Offset(100, 100),
          40,
          Paint()..color = const Color(0x80000000),
          shape: PointShape.cross,
        ),
      );
      expect(_alpha(bytes, 100, 100), _alpha(bytes, 130, 100));
      expect(_alpha(bytes, 100, 130), _alpha(bytes, 130, 100));
    });
  });
}
