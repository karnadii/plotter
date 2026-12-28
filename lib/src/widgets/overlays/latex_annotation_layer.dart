import 'package:material_ui/material_ui.dart';

import '../../annotation/plot_annotation.dart';
import '../rotation.dart';
import '../../rendering/plot_render_context.dart';

/// Widget layer that paints every [LatexAnnotation] in world
/// coordinates using the host-supplied [LatexBuilder].
///
/// Each annotation is wrapped in an `IgnorePointer` so it never
/// steals gestures from the underlying plot — the labels are
/// pure decoration. Sits in the plot's overlay stack between the
/// canvas and the user-defined `PlotOverlay`s.
class LatexAnnotationLayer extends StatelessWidget {
  /// Annotations to render, in z-order (first = bottom).
  final List<PlotAnnotation> annotations;

  /// Render context whose `mapX` / `mapY` convert world
  /// coordinates to screen pixels for the current viewport.
  final PlotRenderContext ctx;

  /// Host-supplied renderer. The plot calls it for each
  /// annotation; if the host forgot to pass a builder the layer
  /// silently no-ops.
  final LatexBuilder? builder;

  /// Creates a layer that paints [annotations] in world coordinates
  /// using [builder] (null builder → empty layer).
  const LatexAnnotationLayer({
    super.key,
    required this.annotations,
    required this.ctx,
    required this.builder,
  });

  /// Renders each annotation via [builder] at its mapped position,
  /// or shrinks when no annotations / no builder.
  @override
  Widget build(BuildContext context) {
    final b = builder;
    if (b == null) return const SizedBox.shrink();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final a in annotations.whereType<LatexAnnotation>())
          RotatedAt(
            pivot: Offset(
              ctx.mapX(a.x) + a.offset.dx,
              ctx.mapY(a.y) + a.offset.dy,
            ),
            rotation: a.rotation,
            child: IgnorePointer(child: b(context, a)),
          ),
      ],
    );
  }
}
