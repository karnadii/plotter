import 'package:material_ui/material_ui.dart';

export '../core/canvas_rotation.dart';

/// Shared rotation primitives used by every text-rendering type
/// in plotter (annotations, series, LaTeX overlays). Three call
/// sites — `TextAnnotation`, `TextSeries`, `LatexAnnotation` —
/// all rotate the same way around a single pivot, so the math
/// lives here once.
///
/// **Convention.** Rotation is in **radians**, **clockwise** in
/// screen-space (because Flutter's y axis points down, the
/// canvas-native `canvas.rotate()` matches the math-native
/// counter-clockwise convention when you read the screen
/// upright). Same direction as `ImageSeries.rotation` and
/// `Transform.rotate(angle)`. Default `0.0` (no rotation).

/// Rotates [child] around [pivot] in the parent's coordinate
/// system.
///
/// The child sees a local origin at [pivot]; rotation is applied
/// around that point. Layout is unchanged — the child still
/// reports its unrotated size; only the visual transform
/// differs. Callers typically `Positioned(left: pivot, top: pivot)`
/// the wrapper inside a `Stack`, so the child's top-left lands
/// at the pivot, then `Transform.rotate(alignment:
/// Alignment.topLeft)` swings it around the same point.
///
/// `child` should lay itself out with its **top-left at (0, 0)**
/// — typically the same widget a `Positioned` would render
/// unrotated. Pointer events are NOT suppressed here; rotation
/// alone shouldn't silently eat gestures. Wrap in
/// `IgnorePointer` at the overlay layer when gestures must
/// pass through to the canvas below.
///
/// ```dart sketch
/// RotatedAt(
///   pivot: Offset(cx, cy),
///   rotation: rotation,
///   child: child, // lay out with top-left at (0, 0)
/// )
/// ```
class RotatedAt extends StatelessWidget {
  /// World anchor (canvas pixels) the child rotates around.
  final Offset pivot;

  /// Rotation in radians; same convention as `Transform.rotate`.
  final double rotation;

  /// Child to render at the pivot. Lay out with top-left at (0,0).
  final Widget child;

  /// Standard `const` constructor.
  const RotatedAt({
    super.key,
    required this.pivot,
    required this.rotation,
    required this.child,
  });

  /// Positions the child at [pivot] and applies [rotation] around
  /// its top-left corner. Skips the `Transform` wrapper when
  /// `rotation == 0` but keeps the `Positioned` so layout shape
  /// is stable across rotation toggles.
  @override
  Widget build(BuildContext context) {
    // Position the child regardless of rotation. When rotation is
    // 0 we skip the Transform wrapper but still emit the same
    // Positioned so the layout shape stays constant — that way a
    // ListenableBuilder that diffs on widget type doesn't churn
    // when the user toggles rotation in/out.
    return Positioned(
      left: pivot.dx,
      top: pivot.dy,
      child: rotation == 0.0
          ? child
          : Transform.rotate(
              angle: rotation,
              alignment: Alignment.topLeft,
              child: child,
            ),
    );
  }
}
