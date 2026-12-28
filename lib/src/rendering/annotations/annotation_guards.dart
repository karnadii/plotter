import 'dart:ui' show Rect;

import '../../config/scale_spec.dart';
import '../../core/guards.dart';

/// Reusable guards for host-supplied annotation painters.
///
/// The built-in annotation renderer applies NaN/log-axis culling and label
/// collision suppression. A custom painter registered through
/// `PlotRenderers.withAnnotation` gets the same primitives
/// here so it can reach parity without copying internal code.
abstract final class AnnotationPaintGuards {
  /// Whether a world-space point is finite and representable on [scale].
  /// Returns `false` for NaN / Infinity and for non-positive coordinates on
  /// logarithmic axes.
  static bool isPlottable(double x, double y, ScaleSpec scale) =>
      x.isFinite &&
      y.isFinite &&
      isPlottableOnScales(
        xScale: scale.xScale,
        yScale: scale.yScale,
        x: x,
        y: y,
      );

  /// Returns [candidate] if it does not overlap any padded rect in [placed],
  /// and appends it. Returns `null` on overlap (suppress the label). This is
  /// the same policy the built-in annotations use.
  static Rect? claimRect(List<Rect> placed, Rect candidate, double pad) {
    final padded = candidate.inflate(pad);
    for (final rect in placed) {
      if (padded.overlaps(rect)) return null;
    }
    placed.add(candidate);
    return candidate;
  }
}
