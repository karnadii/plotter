import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:material_ui/material_ui.dart';

import '../../core/enums.dart';

// cos(30°) — used to compute equilateral-triangle vertices.
const double _cos30 = 0.8660254037844387;

/// Paints a filled circle with [radius] around each of [positions], which has
/// the x and the y of one after the other.
///
/// One call for all of them is many times faster than one for each.
void drawDots(
  Canvas canvas,
  Float32List positions,
  double radius,
  Paint paint,
) {
  final (cap, width) = (paint.strokeCap, paint.strokeWidth);
  paint
    ..strokeCap = StrokeCap.round
    ..strokeWidth = radius * 2;
  canvas.drawRawPoints(PointMode.points, positions, paint);
  paint
    ..strokeCap = cap
    ..strokeWidth = width;
}

/// Paints a single scatter point at [center] with [radius] using [paint].
///
/// Honors every [PointShape] variant. [paint.style] controls whether
/// the shape is filled or stroked (callers should set the style before
/// calling). The cross shape draws as two perpendicular strokes when
/// the paint is stroked, or two filled rectangles when the paint is
/// filled — both produce the same visual plus-sign silhouette.
void drawPointShape(
  Canvas canvas,
  Offset center,
  double radius,
  Paint paint, {
  PointShape shape = PointShape.circle,
}) {
  // drawCircle asserts on negative radius; NaN centers draw garbage.
  if (!radius.isFinite || radius <= 0) return;
  if (!center.dx.isFinite || !center.dy.isFinite) return;
  final r = radius;
  switch (shape) {
    case PointShape.circle:
      canvas.drawCircle(center, r, paint);
    case PointShape.square:
      canvas.drawRect(
        Rect.fromCenter(center: center, width: r * 2, height: r * 2),
        paint,
      );
    case PointShape.diamond:
      final path = Path()
        ..moveTo(center.dx, center.dy - r)
        ..lineTo(center.dx + r, center.dy)
        ..lineTo(center.dx, center.dy + r)
        ..lineTo(center.dx - r, center.dy)
        ..close();
      canvas.drawPath(path, paint);
    case PointShape.triangle:
      // Equilateral triangle pointing up; vertices at top, bottom-left,
      // bottom-right. Bounding box is 2r × 2r.
      final path = Path()
        ..moveTo(center.dx, center.dy - r)
        ..lineTo(center.dx + r * _cos30, center.dy + r * 0.5)
        ..lineTo(center.dx - r * _cos30, center.dy + r * 0.5)
        ..close();
      canvas.drawPath(path, paint);
    case PointShape.cross:
      final half = r * 0.5;
      if (paint.style == PaintingStyle.fill) {
        // Both bars in one path, so a see-through plus is not darker where
        // they cross.
        canvas.drawPath(
          Path()
            ..addRect(
              Rect.fromCenter(center: center, width: r * 2, height: half * 2),
            )
            ..addRect(
              Rect.fromCenter(center: center, width: half * 2, height: r * 2),
            ),
          paint,
        );
      } else {
        // Stroked plus: two perpendicular lines. Stroke properties are
        // honored; we don't need a fresh paint for that.
        canvas.drawLine(
          Offset(center.dx - r, center.dy),
          Offset(center.dx + r, center.dy),
          paint,
        );
        canvas.drawLine(
          Offset(center.dx, center.dy - r),
          Offset(center.dx, center.dy + r),
          paint,
        );
      }
  }
}
