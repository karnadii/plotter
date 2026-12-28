import 'package:material_ui/material_ui.dart';
import 'package:equatable/equatable.dart';

import 'neutral_palette.dart';
import 'plot_overlay_position.dart';

/// Keyboard-shortcut help overlay visual style configuration.
final class HelpOverlayStyle extends Equatable {
  /// Semi-transparent barrier behind the help dialog.
  final Color barrierColor;

  /// Background color of the help dialog.
  final Color backgroundColor;

  /// Border color of the help dialog.
  final Color borderColor;

  /// Color of the keyboard icon in the header.
  final Color headerIconColor;

  /// Color of the close (X) button.
  final Color closeButtonColor;

  /// Background color of key-cap badges (e.g. "F", "R").
  final Color keyCapBackgroundColor;

  /// Border color of key-cap badges.
  final Color keyCapBorderColor;

  /// Text color inside key-cap badges.
  final Color keyCapTextColor;

  /// Base text color for help descriptions.
  final Color textColor;

  /// Outer margin around the dialog.
  final EdgeInsets margin;

  /// Inner padding of the dialog body.
  final EdgeInsets padding;

  /// Border width of the dialog.
  final double borderWidth;

  /// Corner radius of the dialog.
  final double borderRadius;

  /// Size of the keyboard icon in the header.
  final double headerIconSize;

  /// Size of the close (X) icon.
  final double closeIconSize;

  /// Font size of the dialog title.
  final double titleFontSize;

  /// Font size of section titles inside the dialog.
  final double sectionTitleFontSize;

  /// Font size of shortcut row descriptions.
  final double descriptionFontSize;

  /// Font size of shortcut keys (e.g. "F").
  final double keyFontSize;

  /// Inner padding around key-cap badges.
  final EdgeInsets keyCapPadding;

  /// Border width of key-cap badges.
  final double keyCapBorderWidth;

  /// Corner radius of key-cap badges.
  final double keyCapBorderRadius;

  /// Height of the divider between sections.
  final double dividerHeight;

  /// Thickness of the divider between sections.
  final double dividerThickness;

  /// Color of the divider between sections.
  final Color? dividerColor;

  /// Horizontal padding between key-cap and description text.
  final double rowHorizontalPadding;

  /// Vertical padding inside a shortcut row.
  final double rowVerticalPadding;

  /// Where to anchor the dialog on the plot canvas.
  final PlotOverlayPosition position;

  /// Builds a help-overlay style with neutral light defaults.
  const HelpOverlayStyle({
    this.barrierColor = const Color(0x40000000),
    this.backgroundColor = Colors.white,
    this.borderColor = NeutralPalette.shade200,
    this.headerIconColor = NeutralPalette.shade500,
    this.closeButtonColor = NeutralPalette.shade500,
    this.keyCapBackgroundColor = NeutralPalette.shade100,
    this.keyCapBorderColor = NeutralPalette.shade200,
    this.keyCapTextColor = NeutralPalette.shade950,
    this.textColor = NeutralPalette.shade950,
    this.margin = const EdgeInsets.all(24),
    this.padding = const EdgeInsets.all(16),
    this.borderWidth = 1.0,
    this.borderRadius = 12,
    this.headerIconSize = 16,
    this.closeIconSize = 16,
    this.titleFontSize = 14,
    this.sectionTitleFontSize = 13,
    this.descriptionFontSize = 12,
    this.keyFontSize = 12,
    this.keyCapPadding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    this.keyCapBorderWidth = 1.0,
    this.keyCapBorderRadius = 5,
    this.dividerHeight = 8,
    this.dividerThickness = 1.0,
    this.dividerColor,
    this.rowHorizontalPadding = 4,
    this.rowVerticalPadding = 4,
    this.position = const PlotOverlayPosition.anchored(
      alignment: Alignment.center,
    ),
  });

  /// Returns a copy with the given fields replaced.
  HelpOverlayStyle copyWith({
    Color? barrierColor,
    Color? backgroundColor,
    Color? borderColor,
    Color? headerIconColor,
    Color? closeButtonColor,
    Color? keyCapBackgroundColor,
    Color? keyCapBorderColor,
    Color? keyCapTextColor,
    Color? textColor,
    EdgeInsets? margin,
    EdgeInsets? padding,
    double? borderWidth,
    double? borderRadius,
    double? headerIconSize,
    double? closeIconSize,
    double? titleFontSize,
    double? sectionTitleFontSize,
    double? descriptionFontSize,
    double? keyFontSize,
    EdgeInsets? keyCapPadding,
    double? keyCapBorderWidth,
    double? keyCapBorderRadius,
    double? dividerHeight,
    double? dividerThickness,
    Color? dividerColor,
    bool clearDividerColor = false,
    double? rowHorizontalPadding,
    double? rowVerticalPadding,
    PlotOverlayPosition? position,
  }) => HelpOverlayStyle(
    barrierColor: barrierColor ?? this.barrierColor,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    borderColor: borderColor ?? this.borderColor,
    headerIconColor: headerIconColor ?? this.headerIconColor,
    closeButtonColor: closeButtonColor ?? this.closeButtonColor,
    keyCapBackgroundColor: keyCapBackgroundColor ?? this.keyCapBackgroundColor,
    keyCapBorderColor: keyCapBorderColor ?? this.keyCapBorderColor,
    keyCapTextColor: keyCapTextColor ?? this.keyCapTextColor,
    textColor: textColor ?? this.textColor,
    margin: margin ?? this.margin,
    padding: padding ?? this.padding,
    borderWidth: borderWidth ?? this.borderWidth,
    borderRadius: borderRadius ?? this.borderRadius,
    headerIconSize: headerIconSize ?? this.headerIconSize,
    closeIconSize: closeIconSize ?? this.closeIconSize,
    titleFontSize: titleFontSize ?? this.titleFontSize,
    sectionTitleFontSize: sectionTitleFontSize ?? this.sectionTitleFontSize,
    descriptionFontSize: descriptionFontSize ?? this.descriptionFontSize,
    keyFontSize: keyFontSize ?? this.keyFontSize,
    keyCapPadding: keyCapPadding ?? this.keyCapPadding,
    keyCapBorderWidth: keyCapBorderWidth ?? this.keyCapBorderWidth,
    keyCapBorderRadius: keyCapBorderRadius ?? this.keyCapBorderRadius,
    dividerHeight: dividerHeight ?? this.dividerHeight,
    dividerThickness: dividerThickness ?? this.dividerThickness,
    dividerColor: clearDividerColor
        ? null
        : (dividerColor ?? this.dividerColor),
    rowHorizontalPadding: rowHorizontalPadding ?? this.rowHorizontalPadding,
    rowVerticalPadding: rowVerticalPadding ?? this.rowVerticalPadding,
    position: position ?? this.position,
  );

  @override
  List<Object?> get props => [
    barrierColor,
    backgroundColor,
    borderColor,
    headerIconColor,
    closeButtonColor,
    keyCapBackgroundColor,
    keyCapBorderColor,
    keyCapTextColor,
    textColor,
    margin,
    padding,
    borderWidth,
    borderRadius,
    headerIconSize,
    closeIconSize,
    titleFontSize,
    sectionTitleFontSize,
    descriptionFontSize,
    keyFontSize,
    keyCapPadding,
    keyCapBorderWidth,
    keyCapBorderRadius,
    dividerHeight,
    dividerThickness,
    dividerColor,
    rowHorizontalPadding,
    rowVerticalPadding,
    position,
  ];
}
