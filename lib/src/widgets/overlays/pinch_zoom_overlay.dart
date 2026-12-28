import 'package:material_ui/material_ui.dart';

import '../../state/interaction_handler.dart';
import '../../rendering/pan_zoom.dart';
import '../../style/pinch_zoom_overlay_style.dart';
import '../../style/plot_overlay_position.dart';
import 'overlay_chrome.dart';

/// Live "x× zoom" label that appears near the focal point while the
/// user is mid-pinch. Hidden outside of a pinch gesture.
///
/// Style is configurable via [PinchZoomOverlayStyle] — by default a
/// small pill with a translucent dark background and white text,
/// positioned just above the focal point so the user's fingers
/// don't cover it. The label updates every frame as the zoom level
/// changes; the overlay is mounted in the same `RepaintBoundary` as
/// the rest of the interactive layer so it doesn't redraw the static
/// paint.
class PinchZoomOverlay extends StatelessWidget {
  /// Creates a pinch-zoom readout overlay bound to [interactionHandler]
  /// and [panZoom], styled by [style].
  const PinchZoomOverlay({
    super.key,
    required this.interactionHandler,
    required this.panZoom,
    required this.style,
    required this.canvasSize,
  });

  /// Source of pinch-state signals (active, focal point).
  final InteractionHandler interactionHandler;

  /// Current viewport — read for the zoom level shown in the readout.
  final PanZoom panZoom;

  /// Visual style (background, text, padding, position).
  final PinchZoomOverlayStyle style;

  /// Canvas size used to clamp the pill inside all four edges.
  /// Passed from the plot's `LayoutBuilder` (a `LayoutBuilder` must not
  /// be used here: it would sit between the `Stack` and the returned
  /// `Positioned`, which Flutter rejects).
  final Size canvasSize;

  /// Builds the positioned pill while a pinch is active, or a
  /// zero-sized placeholder otherwise.
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        interactionHandler.isPinchingSignal,
        interactionHandler.pinchFocalPointSignal,
      ]),
      builder: (context, _) {
        final isPinching = interactionHandler.isPinchingSignal.value;
        final focal = interactionHandler.pinchFocalPointSignal.value;
        if (!isPinching || focal == null) {
          return const SizedBox.shrink();
        }
        final zoom = panZoom.zoom;
        final textColor = style.textColor;
        final baseTextStyle = style.textStyle;
        final margin = style.position is FollowingPosition
            ? (style.position as FollowingPosition).margin
            : EdgeInsets.zero;
        // Clamp on all four edges so the pill stays visible near the
        // right/bottom edges of small canvases.
        final maxX = (canvasSize.width - 80).clamp(0.0, double.infinity);
        final maxY = (canvasSize.height - 40).clamp(0.0, double.infinity);
        return Positioned(
          // Position above the focal point so fingers don't cover it.
          left: (focal.dx - 32 + margin.left).clamp(0.0, maxX),
          top: (focal.dy - 40 + margin.top).clamp(0.0, maxY),
          child: IgnorePointer(
            child: Opacity(
              opacity: style.opacity,
              child: Container(
                padding: style.padding,
                decoration: BoxDecoration(
                  color: style.backgroundColor,
                  border: Border.all(color: textColor.withValues(alpha: 0.14)),
                  borderRadius: BorderRadius.circular(style.borderRadius),
                  boxShadow: shadcnOverlayShadows(style.backgroundColor),
                ),
                child: Text(
                  _format(zoom),
                  style: (baseTextStyle ?? const TextStyle()).copyWith(
                    color: baseTextStyle?.color ?? textColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Format the zoom level as a short string. `< 1` for zoomed-out,
  /// `> 1` for zoomed-in. Two significant digits is enough for a
  /// glanceable readout.
  static String _format(double zoom) {
    if (zoom >= 10) return 'x${zoom.toStringAsFixed(0)}';
    if (zoom >= 1) return 'x${zoom.toStringAsFixed(1)}';
    return 'x${zoom.toStringAsFixed(2)}';
  }
}
