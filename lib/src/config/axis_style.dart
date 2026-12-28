import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import '../core/enums.dart';

/// Per-axis display configuration for plot axes.
///
/// Used for X, primary Y, and secondary right Y axes. Controls spine
/// visibility, tick labels, arrowheads, step spacing, title styling, and the
/// spine's stroke pattern.
final class AxisStyle extends Equatable {
  /// Whether to draw the axis spine itself.
  final bool showSpine;

  /// Whether to draw numeric labels at each tick mark.
  final bool showTickLabels;

  /// Arrow decoration on axis endpoints.
  final ArrowDirection arrows;

  /// Explicit spacing between major tick marks in world units.
  /// When `null`, the renderer computes step automatically.
  final double? step;

  /// Title text drawn near the axis (e.g. `"x"` or `"Frequency"`).
  final String? title;

  /// Text style for the axis [title].
  final TextStyle? titleStyle;

  /// Text style for tick-mark numeric/π labels.
  final TextStyle? tickLabelStyle;

  /// Color of the axis spine, ticks, and labels.
  final Color? color;

  /// When `true`, tick values at multiples of π are formatted as
  /// `"π"`, `"π/2"`, `"2π"`, etc. (radians mode only).
  final bool usePiLabels;

  /// Stroke pattern for the axis spine.
  final PlotLineStyle lineStyle;

  /// How much of the spine to draw (`full` or `positive`).
  final AxisSpineExtent spineExtent;

  /// Shape of the arrowhead drawn at each axis endpoint when [arrows] is active.
  final ArrowHeadStyle arrowHead;

  /// Whether to draw smaller, unlabeled ticks at minor subdivision positions.
  final bool showMinorTicks;

  /// Creates an axis configuration with sensible defaults.
  const AxisStyle({
    this.showSpine = true,
    this.showTickLabels = true,
    this.arrows = ArrowDirection.none,
    this.step,
    this.title,
    this.titleStyle,
    this.tickLabelStyle,
    this.color,
    this.usePiLabels = false,
    this.lineStyle = PlotLineStyle.solid,
    this.spineExtent = AxisSpineExtent.full,
    this.arrowHead = ArrowHeadStyle.triangle,
    this.showMinorTicks = false,
  });

  /// Axis completely hidden — no spine and no tick labels.
  static const hidden = AxisStyle(showSpine: false, showTickLabels: false);

  /// Axis spine visible, numeric tick labels suppressed.
  static const noLabels = AxisStyle(showTickLabels: false);

  /// Returns a copy with selected fields replaced.
  AxisStyle copyWith({
    bool? showSpine,
    bool? showTickLabels,
    ArrowDirection? arrows,
    double? step,
    bool clearStep = false,
    String? title,
    bool clearTitle = false,
    TextStyle? titleStyle,
    bool clearTitleStyle = false,
    TextStyle? tickLabelStyle,
    bool clearTickLabelStyle = false,
    Color? color,
    bool clearColor = false,
    bool? usePiLabels,
    PlotLineStyle? lineStyle,
    AxisSpineExtent? spineExtent,
    ArrowHeadStyle? arrowHead,
    bool? showMinorTicks,
  }) => AxisStyle(
    showSpine: showSpine ?? this.showSpine,
    showTickLabels: showTickLabels ?? this.showTickLabels,
    arrows: arrows ?? this.arrows,
    step: clearStep ? null : (step ?? this.step),
    title: clearTitle ? null : (title ?? this.title),
    titleStyle: clearTitleStyle ? null : (titleStyle ?? this.titleStyle),
    tickLabelStyle: clearTickLabelStyle
        ? null
        : (tickLabelStyle ?? this.tickLabelStyle),
    color: clearColor ? null : (color ?? this.color),
    usePiLabels: usePiLabels ?? this.usePiLabels,
    lineStyle: lineStyle ?? this.lineStyle,
    spineExtent: spineExtent ?? this.spineExtent,
    arrowHead: arrowHead ?? this.arrowHead,
    showMinorTicks: showMinorTicks ?? this.showMinorTicks,
  );

  @override
  List<Object?> get props => [
    showSpine,
    showTickLabels,
    arrows,
    step,
    title,
    titleStyle,
    tickLabelStyle,
    color,
    usePiLabels,
    lineStyle,
    spineExtent,
    arrowHead,
    showMinorTicks,
  ];
}
