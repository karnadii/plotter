part of 'sampled_curve.dart';

/// A single sampled curve point in world coordinates.
///
/// Only the math coordinates are stored; the canvas-space projection
/// is computed lazily at paint time via the active [PlotRenderContext]
/// so that pan/zoom gestures immediately move the curve along with
/// the grid, without waiting for an asynchronous resample.
final class SampledPoint extends Equatable {
  /// Creates a sample at ([x], [y]); [valid] flags renderability.
  const SampledPoint({
    required this.x,
    required this.y,
    required this.valid,
    this.poiKind,
  });

  /// World-space x coordinate (independent variable).
  final double x;

  /// World-space y coordinate (function value).
  final double y;

  /// Whether this sample is finite and renderable; `false` skips drawing.
  final bool valid;

  /// Semantic role of this point, when it is an interest point
  /// (root, y-intercept, extremum, or curve intersection). `null`
  /// for ordinary sampled points. The renderer uses this to draw
  /// a localized label and to color/size the marker differently
  /// from a generic sample.
  final PoiKind? poiKind;

  /// Sentinel for failed or out-of-domain samples.
  static const invalid = SampledPoint(
    x: double.nan,
    y: double.nan,
    valid: false,
  );

  @override
  List<Object?> get props => [x, y, valid, poiKind];
}
