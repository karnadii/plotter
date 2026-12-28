import 'package:material_ui/material_ui.dart';
import 'package:equatable/equatable.dart';

/// Crosshair cursor style configuration for the plot.
///
/// Controls the color of the crosshair lines and the contrasting
/// stroke behind the snap-result text for readability.
final class CrosshairStyle extends Equatable {
  /// Color of the crosshair lines.
  final Color color;

  /// Color of the halo stroke behind the snap-readout text.
  final Color snapStrokeColor;

  /// Stroke width of the crosshair lines, in logical pixels.
  final double lineWidth;

  /// Optional dash pattern for the crosshair lines.
  final List<double>? dashPattern;

  /// Builds a crosshair style with sensible mid-grey defaults.
  const CrosshairStyle({
    this.color = const Color(0x9E9E9E9E),
    this.snapStrokeColor = Colors.white,
    this.lineWidth = 1.0,
    this.dashPattern,
  });

  /// Returns a copy with the given fields replaced.
  CrosshairStyle copyWith({
    Color? color,
    Color? snapStrokeColor,
    double? lineWidth,
    List<double>? dashPattern,
    bool clearDashPattern = false,
  }) => CrosshairStyle(
    color: color ?? this.color,
    snapStrokeColor: snapStrokeColor ?? this.snapStrokeColor,
    lineWidth: lineWidth ?? this.lineWidth,
    dashPattern: clearDashPattern ? null : (dashPattern ?? this.dashPattern),
  );

  @override
  List<Object?> get props => [color, snapStrokeColor, lineWidth, dashPattern];
}
