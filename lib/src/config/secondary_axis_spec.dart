import 'package:equatable/equatable.dart';

import 'axis_style.dart';

/// Configuration for a secondary (right) Y-axis.
///
/// Series with [YAxisSide.right] scale against this axis instead of the primary
/// left Y-axis. Bounds [yMin] and [yMax] define the world-coordinate range;
/// visual presentation is configured via [style].
final class SecondaryAxisSpec extends Equatable {
  /// Bottom edge of the right Y-axis world range.
  final double yMin;

  /// Top edge of the right Y-axis world range.
  final double yMax;

  /// Presentation options for the right Y-axis.
  final AxisStyle style;

  /// Creates a right-Y-axis config. Requires `yMin < yMax`.
  const SecondaryAxisSpec({
    required this.yMin,
    required this.yMax,
    this.style = const AxisStyle(),
  }) : assert(
         yMin < yMax,
         'SecondaryAxisSpec: yMin ($yMin) must be less than yMax ($yMax)',
       );

  /// Returns a copy with selected fields replaced.
  SecondaryAxisSpec copyWith({double? yMin, double? yMax, AxisStyle? style}) =>
      SecondaryAxisSpec(
        yMin: yMin ?? this.yMin,
        yMax: yMax ?? this.yMax,
        style: style ?? this.style,
      );

  @override
  List<Object?> get props => [yMin, yMax, style];
}
