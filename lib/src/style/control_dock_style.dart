import 'package:material_ui/material_ui.dart';
import 'package:equatable/equatable.dart';

import 'neutral_palette.dart';
import 'plot_overlay_position.dart';

/// Floating control-dock (zoom buttons, fullscreen, help) style config.
final class ControlDockStyle extends Equatable {
  /// Background color of the dock panel.
  final Color backgroundColor;

  /// Border color of the dock panel.
  final Color borderColor;

  /// Color of enabled icon buttons.
  final Color iconColor;

  /// Color of disabled icon buttons.
  final Color disabledIconColor;

  /// Background color on hover for dock buttons.
  final Color hoverColor;

  /// Inner padding of the dock container around its column of buttons.
  final EdgeInsets padding;

  /// Border width of the dock container.
  final double borderWidth;

  /// Corner radius of the dock container.
  final double borderRadius;

  /// Width of the vertical divider strip between button groups.
  final double dividerWidth;

  /// Height of the vertical divider strip between button groups.
  final double dividerHeight;

  /// Vertical padding around the divider.
  final EdgeInsets dividerPadding;

  /// Vertical gap between adjacent dock buttons.
  final double buttonSpacing;

  /// Width and height of each dock button.
  ///
  /// When null, 32 pixels where a mouse is usual. On phones and tablets it is as
  /// large as a finger needs, 48 on Android and 44 on iOS, and smaller in a plot
  /// without the room for that.
  final double? buttonSize;

  /// Corner radius of each dock button.
  final double buttonBorderRadius;

  /// Icon size inside each dock button.
  ///
  /// When null, 15 pixels in a small button and 20 in one for a finger.
  final double? iconSize;

  /// Duration of the hover-color fade on each dock button.
  final Duration hoverDuration;

  /// Wait duration before the tooltip appears on hover.
  final Duration tooltipDuration;

  /// Where to anchor the dock on the plot canvas.
  final PlotOverlayPosition position;

  /// Opacity of the whole dock panel. Separate from
  /// [LegendStyle.opacity] so fading the legend does not fade the
  /// dock and vice versa.
  final double opacity;

  /// Builds a control-dock style with crisp shadcn-style neutral defaults.
  const ControlDockStyle({
    this.backgroundColor = Colors.white,
    this.borderColor = NeutralPalette.shade200,
    this.iconColor = NeutralPalette.shade900,
    this.disabledIconColor = NeutralPalette.shade400,
    this.hoverColor = NeutralPalette.shade100,
    this.padding = const EdgeInsets.all(3),
    this.borderWidth = 1.0,
    this.borderRadius = 8,
    this.dividerWidth = 22,
    this.dividerHeight = 1,
    this.dividerPadding = const EdgeInsets.symmetric(
      vertical: 3,
      horizontal: 2,
    ),
    this.buttonSpacing = 2,
    this.buttonSize,
    this.buttonBorderRadius = 6,
    this.iconSize,
    this.hoverDuration = const Duration(milliseconds: 120),
    this.tooltipDuration = const Duration(milliseconds: 500),
    this.position = const PlotOverlayPosition.anchored(
      alignment: Alignment.topRight,
    ),
    this.opacity = 1.0,
  });

  /// Returns a copy with the given fields replaced.
  ControlDockStyle copyWith({
    Color? backgroundColor,
    Color? borderColor,
    Color? iconColor,
    Color? disabledIconColor,
    Color? hoverColor,
    EdgeInsets? padding,
    double? borderWidth,
    double? borderRadius,
    double? dividerWidth,
    double? dividerHeight,
    EdgeInsets? dividerPadding,
    double? buttonSpacing,
    double? buttonSize,
    bool clearButtonSize = false,
    double? buttonBorderRadius,
    double? iconSize,
    bool clearIconSize = false,
    Duration? hoverDuration,
    Duration? tooltipDuration,
    PlotOverlayPosition? position,
    double? opacity,
  }) => ControlDockStyle(
    backgroundColor: backgroundColor ?? this.backgroundColor,
    borderColor: borderColor ?? this.borderColor,
    iconColor: iconColor ?? this.iconColor,
    disabledIconColor: disabledIconColor ?? this.disabledIconColor,
    hoverColor: hoverColor ?? this.hoverColor,
    padding: padding ?? this.padding,
    borderWidth: borderWidth ?? this.borderWidth,
    borderRadius: borderRadius ?? this.borderRadius,
    dividerWidth: dividerWidth ?? this.dividerWidth,
    dividerHeight: dividerHeight ?? this.dividerHeight,
    dividerPadding: dividerPadding ?? this.dividerPadding,
    buttonSpacing: buttonSpacing ?? this.buttonSpacing,
    buttonSize: clearButtonSize ? null : (buttonSize ?? this.buttonSize),
    buttonBorderRadius: buttonBorderRadius ?? this.buttonBorderRadius,
    iconSize: clearIconSize ? null : (iconSize ?? this.iconSize),
    hoverDuration: hoverDuration ?? this.hoverDuration,
    tooltipDuration: tooltipDuration ?? this.tooltipDuration,
    position: position ?? this.position,
    opacity: opacity ?? this.opacity,
  );

  @override
  List<Object?> get props => [
    backgroundColor,
    borderColor,
    iconColor,
    disabledIconColor,
    hoverColor,
    padding,
    borderWidth,
    borderRadius,
    dividerWidth,
    dividerHeight,
    dividerPadding,
    buttonSpacing,
    buttonSize,
    buttonBorderRadius,
    iconSize,
    hoverDuration,
    tooltipDuration,
    position,
    opacity,
  ];
}
