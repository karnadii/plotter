import 'package:equatable/equatable.dart';

import '../core/enums.dart';
import '../core/guards.dart';
import '../core/transforms.dart';
import 'resolved_config.dart';

/// User-controlled pan/zoom offsets applied on top of the
/// resolved [ViewportSpec].
///
/// [zoom] is multiplicative: `1.0` means no zoom, `2.0`
/// halves the visible range, `0.5` doubles it. [panX] and [panY]
/// move the view.
///
/// NaN, zero, and negative zoom levels are coerced to `1.0` by
/// [copyWith] so the renderer can rely on a well-defined scale.
///
/// Pairs with [ViewportSpec] to make the static-vs-dynamic
/// split explicit.
final class PanZoom extends Equatable {
  /// Multiplicative zoom factor. 1.0 = no zoom, 2.0 = half the
  /// visible range (zoomed in), 0.5 = double the range (zoomed out).
  final double zoom;

  /// How far the view is moved to the right, in world units, or in decades on a
  /// log axis.
  final double panX;

  /// How far the view is moved up, in world units, or in decades on a log axis.
  final double panY;

  /// Default constructor: identity pan/zoom state. [zoom]
  /// must be strictly positive (asserted).
  const PanZoom({this.zoom = 1.0, this.panX = 0.0, this.panY = 0.0})
    : assert(zoom > 0, 'zoom must be greater than 0');

  /// Returns a copy with the given fields replaced. Sanitizes
  /// NaN / non-positive zoom back to `1.0` and NaN pan to `0.0`
  /// so a downstream renderer can't divide by zero.
  PanZoom copyWith({double? zoom, double? panX, double? panY}) {
    final zl = zoom ?? this.zoom;
    final px = panX ?? this.panX;
    final py = panY ?? this.panY;
    // Sanitize NaN in every field, not just zoom. A NaN pan
    // gets pushed to every consumer (Paint transforms, math, log
    // axis) and propagates through to a fully blank frame.
    return PanZoom(
      zoom: zl.isNaN || zl <= 0 ? 1.0 : zl,
      panX: px.isNaN ? 0.0 : px,
      panY: py.isNaN ? 0.0 : py,
    );
  }

  /// Equatable fields used by `==` / `hashCode`. All three fields
  /// participate so a NaN-coerced viewport compares equal to a
  /// sanitized copy.
  @override
  List<Object?> get props => [zoom, panX, panY];

  /// Limits [panZoom] to what `config.interaction` allows.
  ///
  /// The view can be moved by one and a half times its length, and a log axis
  /// stays between 1e-100 and 1e100, where a double can still tell values
  /// apart. Values that are not finite are replaced.
  static PanZoom clamp(PanZoom panZoom, ResolvedConfig config) {
    final interaction = config.interaction;
    final view = config.viewport;
    final zoom = isUsableZoom(panZoom.zoom) ? panZoom.zoom : 1.0;
    double limited(double pan, ScaleType scale, double min, double max) {
      if (pan.isNaN || (interaction.unboundedPan && pan.isInfinite)) return 0;
      final isLog = scale == ScaleType.logarithmic;
      final (min: low, max: high) = isLog
          ? Transforms.logBounds(min, max)
          : (min: min, max: max);
      var reach = (high - low) * 1.5;
      if (reach <= 0) reach = 1.5;
      final moved = interaction.unboundedPan
          ? pan
          : pan.clamp(-reach, reach).toDouble();
      return isLog && high < 100 && low > -100
          ? moved.clamp(-100 - low, 100 - high).toDouble()
          : moved;
    }

    return PanZoom(
      zoom: interaction.unboundedZoom
          ? zoom
          : zoom.clamp(interaction.minZoom, interaction.maxZoom),
      panX: limited(panZoom.panX, config.scale.xScale, view.xMin, view.xMax),
      panY: limited(panZoom.panY, config.scale.yScale, view.yMin, view.yMax),
    );
  }
}
