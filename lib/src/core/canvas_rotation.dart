import 'dart:ui' show Canvas, Offset;

/// Wraps [draw] in a save / translate-to-[pivot] / rotate / draw /
/// restore cycle. Use this from any canvas-side renderer that
/// needs to rotate its content around a fixed point (e.g. the
/// world anchor of a `TextAnnotation`).
void rotateAround(
  Canvas canvas,
  Offset pivot,
  double rotation,
  void Function() draw,
) {
  canvas.save();
  canvas.translate(pivot.dx, pivot.dy);
  if (rotation != 0.0) {
    canvas.rotate(rotation);
  }
  draw();
  canvas.restore();
}
