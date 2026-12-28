import 'package:equatable/equatable.dart';

import 'plot_series.dart';

/// Result of a successful snap-to-curve hit, returned by
/// [SeriesRenderer.snapTo].
///
/// [x] and [y] are the *world-space* coordinates of the
/// snap point (not canvas pixels). [pixelDistance] is the
/// Euclidean distance from the mouse to the snap point in
/// canvas pixels — useful for picking the nearest of several
/// candidates. [series] identifies which series was hit.
///
/// Extends [Equatable] so `InteractiveOverlayPainter.shouldRepaint`
/// can compare old and new results by value instead of identity.
final class SnapResult extends Equatable {
  /// World-space X coordinate of the snap point.
  final double x;

  /// World-space Y coordinate of the snap point.
  final double y;

  /// Euclidean distance (canvas pixels) from the mouse to
  /// the snap point.
  final double pixelDistance;

  /// The series that was hit.
  final PlotSeries series;

  /// `const` constructor. All four fields are required.
  const SnapResult({
    required this.x,
    required this.y,
    required this.pixelDistance,
    required this.series,
  });

  /// Equatable fields used by `==` / `hashCode`.
  @override
  List<Object?> get props => [x, y, pixelDistance, series];
}
