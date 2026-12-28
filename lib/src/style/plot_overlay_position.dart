import 'package:material_ui/material_ui.dart';
import 'package:equatable/equatable.dart';

/// How an overlay is positioned on the plot canvas.
///
/// Use [PlotOverlayPosition.anchored] for corner-anchored overlays
/// (legend, trace, control dock, help dialog) and
/// [PlotOverlayPosition.following] for overlays that track a live
/// point on the plot (selected-series pill, pinch-zoom readout).
///
/// Overlays at the same [alignment] render in `Stack` child order;
/// the last one in `PlotWiring.overlays` paints on top. Use the
/// [EdgeInsets] margin to nudge an overlay away from a corner so
/// multiple overlays at the same anchor don't overlap.
sealed class PlotOverlayPosition extends Equatable {
  /// Const base for the sealed [PlotOverlayPosition] hierarchy.
  const PlotOverlayPosition();

  /// Anchor the overlay to a corner/edge of the plot canvas, with
  /// an optional [margin] from that edge. Defaults to 8px on all
  /// sides so overlays don't sit flush against the canvas edge.
  const factory PlotOverlayPosition.anchored({
    required AlignmentGeometry alignment,
    EdgeInsets margin,
  }) = AnchoredPosition;

  /// Track a live canvas point (set by the overlay itself from
  /// interaction signals) with an optional [margin] from that
  /// point. Used by selected-series pill, pinch-zoom indicator.
  const factory PlotOverlayPosition.following({EdgeInsets margin}) =
      FollowingPosition;
}

/// [PlotOverlayPosition] pinned to a corner/edge of the canvas.
final class AnchoredPosition extends PlotOverlayPosition {
  /// Anchors the overlay at [alignment] with optional [margin].
  const AnchoredPosition({
    required this.alignment,
    this.margin = const EdgeInsets.all(8),
  });

  /// Where on the canvas to place the overlay. e.g.
  /// `Alignment.topRight`, `Alignment.bottomCenter`.
  final AlignmentGeometry alignment;

  /// Distance from the plot edge (for corner anchors) or from
  /// the live point (for [FollowingPosition]).
  final EdgeInsets margin;

  /// Equatable fields — `alignment` and `margin`.
  @override
  List<Object?> get props => [alignment, margin];
}

/// [PlotOverlayPosition] that tracks a live canvas point.
final class FollowingPosition extends PlotOverlayPosition {
  /// Tracks a live point with optional [margin] from it.
  const FollowingPosition({this.margin = EdgeInsets.zero});

  /// Distance from the live canvas point (e.g. the tap that
  /// selected a series, or the pinch focal point).
  final EdgeInsets margin;

  /// Equatable field — `margin`.
  @override
  List<Object?> get props => [margin];
}
