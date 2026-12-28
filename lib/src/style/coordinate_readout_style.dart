import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import 'neutral_palette.dart';
import 'plot_overlay_position.dart';

/// Style configuration for the live coordinate readout overlay.
///
/// The coordinate readout displays the world-space cursor coordinates (and active
/// zoom factor) anchored to [position] (bottom-left by default).
final class CoordinateReadoutStyle extends Equatable {
  /// Whether to show the coordinate readout.
  final bool showReadout;

  /// Background color of the readout panel.
  final Color backgroundColor;

  /// Border color of the readout panel.
  final Color borderColor;

  /// Border width of the readout panel.
  final double borderWidth;

  /// Corner radius of the readout panel.
  final double borderRadius;

  /// Opacity multiplier (0.0–1.0) applied to the readout panel.
  final double opacity;

  /// Inner padding of the readout panel.
  final EdgeInsets padding;

  /// Horizontal gap between the X, Y, and zoom items.
  final double itemSpacing;

  /// Horizontal gap between a coordinate label (`X`, `Y`, `Z`) and its value.
  final double labelValueSpacing;

  /// Text style for the coordinate axis labels (`X`, `Y`, `Z`).
  final TextStyle? labelStyle;

  /// Text style for the coordinate numeric values.
  final TextStyle? valueStyle;

  /// Where the readout sits on the plot canvas.
  final PlotOverlayPosition position;

  /// Builds a coordinate-readout style with crisp defaults.
  const CoordinateReadoutStyle({
    this.showReadout = true,
    this.backgroundColor = Colors.white,
    this.borderColor = NeutralPalette.shade200,
    this.borderWidth = 1.0,
    this.borderRadius = 8,
    this.opacity = 0.96,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    this.itemSpacing = 10,
    this.labelValueSpacing = 5,
    this.labelStyle,
    this.valueStyle,
    this.position = const PlotOverlayPosition.anchored(
      alignment: Alignment.bottomLeft,
    ),
  });

  /// Suppresses the coordinate readout (`showReadout = false`).
  static const hidden = CoordinateReadoutStyle(showReadout: false);

  /// Returns a copy with selected fields replaced.
  CoordinateReadoutStyle copyWith({
    bool? showReadout,
    Color? backgroundColor,
    Color? borderColor,
    double? borderWidth,
    double? borderRadius,
    double? opacity,
    EdgeInsets? padding,
    double? itemSpacing,
    double? labelValueSpacing,
    TextStyle? labelStyle,
    bool clearLabelStyle = false,
    TextStyle? valueStyle,
    bool clearValueStyle = false,
    PlotOverlayPosition? position,
  }) => CoordinateReadoutStyle(
    showReadout: showReadout ?? this.showReadout,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    borderColor: borderColor ?? this.borderColor,
    borderWidth: borderWidth ?? this.borderWidth,
    borderRadius: borderRadius ?? this.borderRadius,
    opacity: opacity ?? this.opacity,
    padding: padding ?? this.padding,
    itemSpacing: itemSpacing ?? this.itemSpacing,
    labelValueSpacing: labelValueSpacing ?? this.labelValueSpacing,
    labelStyle: clearLabelStyle ? null : (labelStyle ?? this.labelStyle),
    valueStyle: clearValueStyle ? null : (valueStyle ?? this.valueStyle),
    position: position ?? this.position,
  );

  @override
  List<Object?> get props => [
    showReadout,
    backgroundColor,
    borderColor,
    borderWidth,
    borderRadius,
    opacity,
    padding,
    itemSpacing,
    labelValueSpacing,
    labelStyle,
    valueStyle,
    position,
  ];
}
