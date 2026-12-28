import 'package:material_ui/material_ui.dart';
import 'package:equatable/equatable.dart';

/// Zoom-to-rect selection rectangle visual style.
final class PlotSelectionStyle extends Equatable {
  /// Semi-transparent fill color of the selection rectangle.
  final Color fillColor;

  /// Border color of the selection rectangle.
  final Color borderColor;

  /// Border width of the selection rectangle, in logical pixels.
  final double borderWidth;

  /// Builds a selection-rectangle style with a neutral greyscale palette.
  const PlotSelectionStyle({
    this.fillColor = const Color(0x1A000000), // Light monochrome overlay
    this.borderColor = const Color(0xFF71717A), // Neutral grey
    this.borderWidth = 1.0,
  });

  /// Returns a copy with the given fields replaced.
  PlotSelectionStyle copyWith({
    Color? fillColor,
    Color? borderColor,
    double? borderWidth,
  }) => PlotSelectionStyle(
    fillColor: fillColor ?? this.fillColor,
    borderColor: borderColor ?? this.borderColor,
    borderWidth: borderWidth ?? this.borderWidth,
  );

  @override
  List<Object?> get props => [fillColor, borderColor, borderWidth];
}
