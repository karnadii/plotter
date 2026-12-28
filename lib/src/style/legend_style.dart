import 'package:material_ui/material_ui.dart';
import 'package:equatable/equatable.dart';

import 'neutral_palette.dart';
import 'plot_overlay_position.dart';

/// Expression-legend overlay style configuration.
///
/// Controls the series-expression legend (top-left by default), its
/// fonts, colors, opacity, and panel chrome.
///
/// Use [position] to anchor the legend to a different corner, or
/// [LegendStyle.hidden] to suppress the legend entirely.
final class LegendStyle extends Equatable {
  /// Whether to show the series-expression legend.
  final bool showLegend;

  /// Style for series labels in the expression legend.
  final TextStyle? textStyle;

  /// Inner padding of legend panels.
  final EdgeInsets padding;

  /// Border width of legend panels.
  final double borderWidth;

  /// Corner radius of legend panels.
  final double borderRadius;

  /// Background color of legend panels.
  final Color backgroundColor;

  /// Border color of legend panels.
  final Color borderColor;

  /// Opacity (0.0–1.0) of the legend background.
  final double opacity;

  /// Width and height of each color swatch.
  final double swatchSize;

  /// Corner radius of each color swatch.
  final double swatchBorderRadius;

  /// Vertical padding inside a single expression row.
  final double rowVerticalPadding;

  /// Horizontal gap between elements inside a row.
  final double rowSpacing;

  /// Gap between a label and its coordinate value.
  final double labelValueSpacing;

  /// Where to anchor the legend on the plot canvas. Default is
  /// top-left of the axis area.
  final PlotOverlayPosition position;

  /// How much of the canvas the legend may cover, as a part of its width and
  /// height. A longer legend scrolls, and labels that are too wide end in an
  /// ellipsis.
  final Size maxExtent;

  /// When true (default), render a color-scale bar inside the
  /// legend panel for every `HeatmapSeries` in the spec. Set
  /// false to suppress the bar (e.g. when the user provides
  /// their own color-scale overlay).
  final bool showColorScale;

  /// Builds a visible legend style with crisp neutral defaults.
  const LegendStyle({
    this.showLegend = true,
    this.textStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    this.borderWidth = 1.0,
    this.borderRadius = 8,
    this.backgroundColor = Colors.white,
    this.borderColor = NeutralPalette.shade200,
    this.opacity = 0.96,
    this.swatchSize = 10,
    this.swatchBorderRadius = 3,
    this.rowVerticalPadding = 3,
    this.rowSpacing = 8,
    this.labelValueSpacing = 4,
    this.position = const PlotOverlayPosition.anchored(
      alignment: Alignment.topLeft,
    ),
    this.maxExtent = const Size(0.6, 0.5),
    this.showColorScale = true,
  });

  /// Suppresses the legend while matching default panel chrome metrics.
  static const hidden = LegendStyle(showLegend: false);

  /// Returns a copy with the given fields replaced.
  LegendStyle copyWith({
    bool? showLegend,
    TextStyle? textStyle,
    bool clearTextStyle = false,
    EdgeInsets? padding,
    double? borderWidth,
    double? borderRadius,
    Color? backgroundColor,
    Color? borderColor,
    double? opacity,
    double? swatchSize,
    double? swatchBorderRadius,
    double? rowVerticalPadding,
    double? rowSpacing,
    double? labelValueSpacing,
    PlotOverlayPosition? position,
    Size? maxExtent,
    bool? showColorScale,
  }) => LegendStyle(
    showLegend: showLegend ?? this.showLegend,
    textStyle: clearTextStyle ? null : (textStyle ?? this.textStyle),
    padding: padding ?? this.padding,
    borderWidth: borderWidth ?? this.borderWidth,
    borderRadius: borderRadius ?? this.borderRadius,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    borderColor: borderColor ?? this.borderColor,
    opacity: opacity ?? this.opacity,
    swatchSize: swatchSize ?? this.swatchSize,
    swatchBorderRadius: swatchBorderRadius ?? this.swatchBorderRadius,
    rowVerticalPadding: rowVerticalPadding ?? this.rowVerticalPadding,
    rowSpacing: rowSpacing ?? this.rowSpacing,
    labelValueSpacing: labelValueSpacing ?? this.labelValueSpacing,
    position: position ?? this.position,
    maxExtent: maxExtent ?? this.maxExtent,
    showColorScale: showColorScale ?? this.showColorScale,
  );

  @override
  List<Object?> get props => [
    showLegend,
    textStyle,
    padding,
    borderWidth,
    borderRadius,
    backgroundColor,
    borderColor,
    opacity,
    swatchSize,
    swatchBorderRadius,
    rowVerticalPadding,
    rowSpacing,
    labelValueSpacing,
    position,
    maxExtent,
    showColorScale,
  ];
}
