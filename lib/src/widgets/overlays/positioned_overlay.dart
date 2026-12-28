import 'package:material_ui/material_ui.dart';

import '../../style/plot_overlay_position.dart';

/// Puts [child] where a [PlotOverlayPosition] says, inside a `Stack` over the
/// plot.
///
/// An [AnchoredPosition] keeps its margin from the edge of the data, which
/// [inset] gives: `ResolvedConfig.padding`. The child has at most the room
/// between the margins. A [FollowingPosition] returns [child] as it is, because
/// such an overlay finds its place from live signals.
class PositionedOverlay extends StatelessWidget {
  /// Creates an overlay positioned per [position] inside an inset canvas.
  const PositionedOverlay({
    super.key,
    required this.position,
    required this.inset,
    required this.child,
  });

  /// Where to anchor (or what to follow) on the canvas.
  final PlotOverlayPosition position;

  /// Axis inset of the plot padding, in logical pixels.
  final EdgeInsets inset;

  /// The overlay widget to position.
  final Widget child;

  /// Resolves [position] into the matching `Positioned` (or returns
  /// [child] unchanged for [FollowingPosition]).
  @override
  Widget build(BuildContext context) {
    return switch (position) {
      AnchoredPosition(:final alignment, :final margin) => _anchored(
        context,
        alignment.resolve(Directionality.of(context)),
        margin,
      ),
      FollowingPosition() => child,
    };
  }

  Widget _anchored(
    BuildContext context,
    Alignment alignment,
    EdgeInsets margin,
  ) {
    final edges = inset + margin;
    return Positioned(
      left: edges.left,
      top: edges.top,
      right: edges.right,
      bottom: edges.bottom,
      child: Align(alignment: alignment, child: child),
    );
  }
}
