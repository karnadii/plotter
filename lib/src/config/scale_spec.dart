import 'package:equatable/equatable.dart';

import '../core/enums.dart';

/// Configuration for the per-axis scale, axis data type, and angle units.
final class ScaleSpec extends Equatable {
  /// Scale (linear or logarithmic) applied to the x-axis.
  final ScaleType xScale;

  /// Scale (linear or logarithmic) applied to the y-axis.
  final ScaleType yScale;

  /// Whether the x-axis represents numerical values or date/time values.
  final AxisType xAxisType;

  /// Whether the y-axis represents numerical values or date/time values.
  final AxisType yAxisType;

  /// Angle unit for trigonometric tick labels.
  final AngleUnit angleUnit;

  /// Creates a [ScaleSpec] with the given per-axis settings.
  const ScaleSpec({
    this.xScale = ScaleType.linear,
    this.yScale = ScaleType.linear,
    this.xAxisType = AxisType.numerical,
    this.yAxisType = AxisType.numerical,
    this.angleUnit = AngleUnit.radians,
  });

  /// Preset: logarithmic x-axis, linear y-axis.
  static const logX = ScaleSpec(xScale: ScaleType.logarithmic);

  /// Preset: linear x-axis, logarithmic y-axis.
  static const logY = ScaleSpec(yScale: ScaleType.logarithmic);

  /// Preset: logarithmic x-axis and y-axis.
  static const logLog = ScaleSpec(
    xScale: ScaleType.logarithmic,
    yScale: ScaleType.logarithmic,
  );

  /// Preset: linear y, date/time x-axis.
  static const dateTimeX = ScaleSpec(xAxisType: AxisType.dateTime);

  /// Preset: linear x, date/time y-axis.
  static const dateTimeY = ScaleSpec(yAxisType: AxisType.dateTime);

  /// Returns a copy with the given fields replaced.
  ScaleSpec copyWith({
    ScaleType? xScale,
    ScaleType? yScale,
    AxisType? xAxisType,
    AxisType? yAxisType,
    AngleUnit? angleUnit,
  }) => ScaleSpec(
    xScale: xScale ?? this.xScale,
    yScale: yScale ?? this.yScale,
    xAxisType: xAxisType ?? this.xAxisType,
    yAxisType: yAxisType ?? this.yAxisType,
    angleUnit: angleUnit ?? this.angleUnit,
  );

  @override
  List<Object?> get props => [xScale, yScale, xAxisType, yAxisType, angleUnit];
}
