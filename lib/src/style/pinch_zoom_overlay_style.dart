import 'package:material_ui/material_ui.dart';
import 'package:equatable/equatable.dart';

import 'neutral_palette.dart';
import 'plot_overlay_position.dart';

/// Live "x× zoom" pill style for the pinch-zoom overlay.
///
/// Shown near the focal point while the user is mid-pinch. Has
/// translucent backdrop and rounded corners so it floats over
/// any plot background.
final class PinchZoomOverlayStyle extends Equatable {
  /// Background color of the pill (typically semi-transparent).
  final Color backgroundColor;

  /// Text color used for the zoom readout.
  final Color textColor;

  /// Text style for the zoom readout. Merged with [textColor].
  final TextStyle? textStyle;

  /// Inner padding of the pill around the readout text.
  final EdgeInsets padding;

  /// Corner radius of the pill.
  final double borderRadius;

  /// Opacity multiplier on [backgroundColor] (0.0–1.0).
  final double opacity;

  /// Where the pill sits. Tracks the pinch focal point (use
  /// [PlotOverlayPosition.following]) by default.
  final PlotOverlayPosition position;

  /// Builds a pinch-zoom pill style with dark-on-light defaults that
  /// float over the plot while a pinch gesture is active.
  const PinchZoomOverlayStyle({
    this.backgroundColor = NeutralPalette.shade900,
    this.textColor = NeutralPalette.shade50,
    this.textStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    this.borderRadius = 999,
    this.opacity = 0.95,
    this.position = const PlotOverlayPosition.following(),
  });

  /// Returns a copy with the given fields replaced.
  PinchZoomOverlayStyle copyWith({
    Color? backgroundColor,
    Color? textColor,
    TextStyle? textStyle,
    bool clearTextStyle = false,
    EdgeInsets? padding,
    double? borderRadius,
    double? opacity,
    PlotOverlayPosition? position,
  }) => PinchZoomOverlayStyle(
    backgroundColor: backgroundColor ?? this.backgroundColor,
    textColor: textColor ?? this.textColor,
    textStyle: clearTextStyle ? null : (textStyle ?? this.textStyle),
    padding: padding ?? this.padding,
    borderRadius: borderRadius ?? this.borderRadius,
    opacity: opacity ?? this.opacity,
    position: position ?? this.position,
  );

  @override
  List<Object?> get props => [
    backgroundColor,
    textColor,
    textStyle,
    padding,
    borderRadius,
    opacity,
    position,
  ];
}
