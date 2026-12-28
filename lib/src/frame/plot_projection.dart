import '../core/enums.dart';

/// Minimal coordinate projection interface needed by sampled curve geometry and
/// hit-testing (`buildPath`, `findNearest`, `findPoiHit`).
///
/// Extracted into `frame/` so `SampledCurve` does not depend on the full
/// rendering layer (`PlotRenderContext`).
abstract interface class PlotProjection {
  /// Maps a world X coordinate to its canvas X coordinate in logical pixels.
  double mapX(double x);

  /// Maps a world Y coordinate to its canvas Y coordinate in logical pixels.
  double mapY(double y);

  /// Maps a world Y coordinate to its canvas Y coordinate on [yAxis].
  double mapYForAxis(double y, YAxisSide yAxis);

  /// Current viewport zoom multiplier used for scaling dash patterns cleanly.
  double get zoom;
}
