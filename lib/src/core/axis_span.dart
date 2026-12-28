import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import 'enums.dart';

/// A stretch of an axis that is divided evenly on the canvas.
///
/// On a linear axis equal steps in world units are equal steps on the canvas.
/// On a logarithmic axis equal factors are, so a grid that is sampled at even
/// world distances would put nearly all its samples into the last decade.
final class AxisSpan extends Equatable {
  /// Creates the span from [min] to [max] on an axis of the given [scale].
  const AxisSpan(this.min, this.max, {this.scale = ScaleType.linear});

  /// World value where the span starts.
  final double min;

  /// World value where the span ends.
  final double max;

  /// Scale of the axis.
  final ScaleType scale;

  bool get _isLog => scale == ScaleType.logarithmic && min > 0 && max > 0;

  /// World value at [fraction] of the way along the canvas.
  double at(double fraction) {
    if (!_isLog) return min + fraction * (max - min);
    return min * math.pow(max / min, fraction);
  }

  /// The span that also covers [fraction] of its canvas length on each side.
  AxisSpan inflate(double fraction) =>
      AxisSpan(at(-fraction), at(1 + fraction), scale: scale);

  @override
  List<Object?> get props => [min, max, scale];
}
