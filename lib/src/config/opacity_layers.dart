import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// Explicit opacities for the chrome layers.
///
/// Defaults to composited alpha values (axis 1.0, major grid 0.68, minor
/// grid 0.60, sub-minor 0.52) so overlapping layers keep clear visual hierarchy
/// on both light and dark backgrounds.
@immutable
final class OpacityLayers extends Equatable {
  /// Creates an opacity layer set.
  const OpacityLayers({
    required this.axis,
    required this.major,
    required this.minor,
    this.subMinor = 0.52,
  }) : assert(axis >= 0 && axis <= 1),
       assert(major >= 0 && major <= 1),
       assert(minor >= 0 && minor <= 1),
       assert(subMinor >= 0 && subMinor <= 1);

  /// Opacity of axis spines and tick marks.
  final double axis;

  /// Opacity of major grid lines, applied over minor lines.
  final double major;

  /// Opacity of minor grid lines and rays.
  final double minor;

  /// Opacity of sub-minor grid lines and rays.
  final double subMinor;

  /// Default composited opacities (1.0 / 0.68 / 0.60 / 0.52).
  static const standard = OpacityLayers(
    axis: 1.0,
    major: 0.68,
    minor: 0.60,
    subMinor: 0.52,
  );

  /// Fully opaque layers across axes and all grid tiers.
  static const opaque = OpacityLayers(axis: 1, major: 1, minor: 1, subMinor: 1);

  /// Returns a copy with any provided layer opacities replaced.
  OpacityLayers copyWith({
    double? axis,
    double? major,
    double? minor,
    double? subMinor,
  }) => OpacityLayers(
    axis: axis ?? this.axis,
    major: major ?? this.major,
    minor: minor ?? this.minor,
    subMinor: subMinor ?? this.subMinor,
  );

  /// The effective alpha to stroke major lines with so that a major line
  /// drawn over a minor line composites to [major].
  double get compositeMajorAlpha {
    if (minor >= 1) return major.clamp(0.0, 1.0);
    final value = 1 - (1 - major) / (1 - minor);
    return value.isFinite ? value.clamp(0.0, 1.0) : major.clamp(0.0, 1.0);
  }

  @override
  List<Object?> get props => [axis, major, minor, subMinor];
}
