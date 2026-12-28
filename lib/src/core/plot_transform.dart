import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import 'plot_geometry.dart';

/// A movement of the plane that keeps every angle: it moves, turns, mirrors and
/// scales, or does several of these at once.
///
/// `PlotSeries.transformedBy` does it to a shape, and [apply] to a point:
///
/// ```dart
/// // Turned by a quarter around (2, 0), and then moved up.
/// final transform = PlotTransform.rotation(math.pi / 2, center: Offset(2, 0))
///     .then(const PlotTransform.translation(Offset(0, 1)));
///
/// final square = RectangleSeries(center: PlotPoint.zero, width: '1', height: '1');
/// final moved = square.transformedBy(transform);
/// ```
@immutable
final class PlotTransform extends Equatable {
  // A point is a complex number z here. The transform is z * factor + shift, on
  // the mirror image of z in the x axis when it mirrors.
  const PlotTransform._(this._factor, this._shift, {this.mirrors = false});

  /// Moves everything by [distance].
  const PlotTransform.translation(Offset distance)
    : this._(const Offset(1, 0), distance);

  /// Turns everything counter-clockwise by [angle] radians around [center].
  factory PlotTransform.rotation(double angle, {Offset center = Offset.zero}) =>
      PlotTransform._around(
        center,
        Offset(_clean(math.cos(angle)), _clean(math.sin(angle))),
      );

  /// Makes every distance from [center] [factor] times as long. A negative
  /// factor also takes everything to the other side.
  ///
  /// Throws [ArgumentError] when [factor] is zero or not finite.
  factory PlotTransform.dilation(double factor, {Offset center = Offset.zero}) {
    if (factor == 0 || !factor.isFinite) {
      throw ArgumentError.value(factor, 'factor', 'must be finite, and not 0');
    }
    return PlotTransform._around(center, Offset(factor, 0));
  }

  /// Mirrors everything in the infinite [line].
  ///
  /// Throws [ArgumentError] when its two points are the same. To mirror in a
  /// point, turn everything around it by pi.
  factory PlotTransform.reflection(PlotLine line) {
    final (from, to) = line;
    final way = to - from;
    if (way == Offset.zero || !way.isFinite) {
      throw ArgumentError.value(line, 'line', 'needs two different points');
    }
    final factor = _times(way, way) / way.distanceSquared;
    return PlotTransform._(
      factor,
      from - _times(factor, _conjugate(from)),
      mirrors: true,
    );
  }

  factory PlotTransform._around(Offset center, Offset factor) =>
      PlotTransform._(factor, center - _times(factor, center));

  final Offset _factor;
  final Offset _shift;

  /// Whether it turns shapes into their mirror image, as a [reflection] does.
  final bool mirrors;

  /// How many times as long every distance gets.
  double get scale => _factor.distance;

  /// The angle by which everything is turned, in radians, counter-clockwise. For
  /// one that [mirrors] this happens after mirroring in the x axis.
  double get angle => _factor.direction;

  /// Where [point] goes.
  Offset apply(Offset point) =>
      _times(_factor, mirrors ? _conjugate(point) : point) + _shift;

  /// This one, and then [next].
  PlotTransform then(PlotTransform next) => PlotTransform._(
    _times(next._factor, next.mirrors ? _conjugate(_factor) : _factor),
    next.apply(_shift),
    mirrors: mirrors != next.mirrors,
  );

  /// The one that takes everything back.
  PlotTransform get inverse {
    final back = _conjugate(_factor) / _factor.distanceSquared;
    final factor = mirrors ? _conjugate(back) : back;
    return PlotTransform._(
      factor,
      -_times(factor, mirrors ? _conjugate(_shift) : _shift),
      mirrors: mirrors,
    );
  }

  static Offset _times(Offset a, Offset b) =>
      Offset(a.dx * b.dx - a.dy * b.dy, a.dx * b.dy + a.dy * b.dx);

  static Offset _conjugate(Offset z) => Offset(z.dx, -z.dy);

  /// A quarter turn should not leave 1e-17 of the old direction behind.
  static double _clean(double value) => value.abs() < 1e-15 ? 0 : value;

  @override
  List<Object?> get props => [_factor, _shift, mirrors];
}
