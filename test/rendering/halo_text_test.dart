// The halo layout of a label is cached against its source painter. The cache
// must be invisible: identical pixels for identical inputs, and a rebuilt
// halo whenever the colour, stroke width or text changes.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/rendering/drawing/halo_text.dart';

TextPainter _painter(String text) => TextPainter(
  text: TextSpan(
    text: text,
    style: const TextStyle(color: Colors.black, fontSize: 16),
  ),
  textDirection: TextDirection.ltr,
)..layout();

Future<Uint8List> _render(
  TextPainter painter,
  Color halo, {
  double strokeWidth = 3,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 120, 40),
    Paint()..color = Colors.white,
  );
  paintTextWithHalo(
    canvas,
    painter,
    const Offset(10, 8),
    halo,
    strokeWidth: strokeWidth,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(120, 40);
  final data = await image.toByteData();
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  testWidgets('cached halo paints identical pixels', (tester) async {
    await tester.runAsync(() async {
      final painter = _painter('12.5');
      final first = await _render(painter, Colors.red);
      final second = await _render(painter, Colors.red);
      final fresh = await _render(_painter('12.5'), Colors.red);

      expect(second, first, reason: 'a cache hit must not change the output');
      expect(fresh, first, reason: 'a cold layout must match the cached one');
    });
  });

  testWidgets('a different halo colour or width rebuilds the halo', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final painter = _painter('12.5');
      final red = await _render(painter, Colors.red);
      final blue = await _render(painter, Colors.blue);
      final wide = await _render(painter, Colors.red, strokeWidth: 8);

      expect(blue, isNot(red), reason: 'colour change must not reuse the halo');
      expect(wide, isNot(red), reason: 'width change must not reuse the halo');
      // Going back to the original inputs reproduces the original pixels.
      expect(await _render(painter, Colors.red), red);
    });
  });

  testWidgets('a painter whose text changes gets a new halo', (tester) async {
    await tester.runAsync(() async {
      final painter = _painter('12.5');
      final before = await _render(painter, Colors.red);

      painter
        ..text = const TextSpan(
          text: '99',
          style: TextStyle(color: Colors.black, fontSize: 16),
        )
        ..layout();
      final after = await _render(painter, Colors.red);
      final fresh = await _render(_painter('99'), Colors.red);

      expect(after, isNot(before));
      expect(after, fresh);
    });
  });

  testWidgets('empty text takes the plain path', (tester) async {
    await tester.runAsync(() async {
      final empty = _painter('');
      final out = await _render(empty, Colors.red);
      // Only the white background was drawn.
      expect(out.every((b) => b == 255), isTrue);
    });
  });
}
