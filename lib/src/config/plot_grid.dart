import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import '../core/enums.dart';

/// Configuration for the plot background grid.
///
/// Use one of the concrete grid variants:
/// - [CartesianGrid]: rectangular X/Y grid lines (default).
/// - [PolarGrid]: concentric circles and radial rays.
/// - [DotGrid]: grid of dots at major intersections.
/// - [IsometricGrid]: equilateral triangular grid lines (default 30°, 90°, 150°).
/// - [NoGrid] / [PlotGrid.none]: disables the grid.
sealed class PlotGrid extends Equatable {
  /// Base const constructor for grid variants.
  const PlotGrid();

  /// Disables grid rendering entirely.
  static const PlotGrid none = NoGrid();
}

/// Disables background grid rendering.
final class NoGrid extends PlotGrid {
  /// Creates a disabled grid configuration.
  const NoGrid();

  @override
  List<Object?> get props => const [];
}

/// Rectangular Cartesian grid with optional minor and sub-minor subdivisions.
final class CartesianGrid extends PlotGrid {
  /// Color for major grid lines. When `null`, [ResolvedConfig] adapts the
  /// grid palette to the active plot background color.
  final Color? color;

  /// Stroke width for major grid lines in logical pixels.
  final double lineWidth;

  /// Stroke pattern for major grid lines.
  final PlotLineStyle lineStyle;

  /// Whether to draw minor grid lines between major intervals.
  final bool showMinor;

  /// Number of subdivisions per major interval for minor grid lines.
  /// When `null`, computed automatically from major spacing.
  final int? minorSubdivisions;

  /// Color for minor grid lines. When `null`, derived from [color].
  final Color? minorColor;

  /// Stroke width for minor grid lines in logical pixels.
  final double minorLineWidth;

  /// Whether to draw sub-minor (3rd-level) grid lines between minor lines.
  final bool showSubMinor;

  /// Color for sub-minor grid lines. When `null`, derived from [color].
  final Color? subMinorColor;

  /// Stroke width for sub-minor grid lines in logical pixels.
  final double subMinorLineWidth;

  /// Creates a Cartesian grid configuration.
  const CartesianGrid({
    this.color,
    this.lineWidth = 1.0,
    this.lineStyle = PlotLineStyle.solid,
    this.showMinor = true,
    this.minorSubdivisions,
    this.minorColor,
    this.minorLineWidth = 0.75,
    this.showSubMinor = false,
    this.subMinorColor,
    this.subMinorLineWidth = 0.5,
  }) : assert(
         minorSubdivisions == null || minorSubdivisions > 0,
         'CartesianGrid: `minorSubdivisions` must be > 0 when provided.',
       );

  /// Cartesian grid with only major lines (no minor or sub-minor subdivisions).
  static const majorOnly = CartesianGrid(showMinor: false, showSubMinor: false);

  /// Cartesian grid with both minor and sub-minor subdivisions enabled.
  static const detailed = CartesianGrid(showMinor: true, showSubMinor: true);

  /// Returns a copy with the specified fields replaced.
  CartesianGrid copyWith({
    Color? color,
    bool clearColor = false,
    double? lineWidth,
    PlotLineStyle? lineStyle,
    bool? showMinor,
    int? minorSubdivisions,
    bool clearMinorSubdivisions = false,
    Color? minorColor,
    bool clearMinorColor = false,
    double? minorLineWidth,
    bool? showSubMinor,
    Color? subMinorColor,
    bool clearSubMinorColor = false,
    double? subMinorLineWidth,
  }) => CartesianGrid(
    color: clearColor ? null : (color ?? this.color),
    lineWidth: lineWidth ?? this.lineWidth,
    lineStyle: lineStyle ?? this.lineStyle,
    showMinor: showMinor ?? this.showMinor,
    minorSubdivisions: clearMinorSubdivisions
        ? null
        : (minorSubdivisions ?? this.minorSubdivisions),
    minorColor: clearMinorColor ? null : (minorColor ?? this.minorColor),
    minorLineWidth: minorLineWidth ?? this.minorLineWidth,
    showSubMinor: showSubMinor ?? this.showSubMinor,
    subMinorColor: clearSubMinorColor
        ? null
        : (subMinorColor ?? this.subMinorColor),
    subMinorLineWidth: subMinorLineWidth ?? this.subMinorLineWidth,
  );

  @override
  List<Object?> get props => [
    color,
    lineWidth,
    lineStyle,
    showMinor,
    minorSubdivisions,
    minorColor,
    minorLineWidth,
    showSubMinor,
    subMinorColor,
    subMinorLineWidth,
  ];
}

/// Polar grid composed of concentric circles and radial rays.
final class PolarGrid extends PlotGrid {
  /// Color for major rings and rays. When `null`, [ResolvedConfig] adapts to
  /// the active plot background color.
  final Color? color;

  /// Stroke width for major rings and rays in logical pixels.
  final double lineWidth;

  /// Stroke pattern for major rings and rays.
  final PlotLineStyle lineStyle;

  /// Whether to draw minor grid lines unless overridden by
  /// [showMinorConcentric] or [showMinorRadial].
  final bool showMinor;

  /// Fallback minor subdivision count when [concentricSubdivisions] is `null`.
  final int? minorSubdivisions;

  /// Color for minor rings and rays. When `null`, derived from [color].
  final Color? minorColor;

  /// Stroke width for minor rings and rays in logical pixels.
  final double minorLineWidth;

  /// Whether to draw sub-minor concentric rings and radial rays.
  final bool showSubMinor;

  /// Color for sub-minor rings and rays. When `null`, derived from [color].
  final Color? subMinorColor;

  /// Stroke width for sub-minor rings and rays in logical pixels.
  final double subMinorLineWidth;

  /// Number of evenly-spaced major radial lines (default 12).
  final int radialLineCount;

  /// Subdivisions between major concentric circles. Falls back to
  /// [minorSubdivisions] when `null`.
  final int? concentricSubdivisions;

  /// Subdivisions between major radial lines (default 2). When `null`, derived
  /// from [minorSubdivisions] or the radial line count.
  final int? radialSubdivisions;

  /// Overrides [showMinor] for concentric circles when non-null.
  final bool? showMinorConcentric;

  /// Whether to show minor radial rays between major rays.
  final bool? showMinorRadial;

  /// Whether to draw numeric radius labels on concentric circles.
  final bool showRadiusLabels;

  /// Whether to draw the angles around the rings, in the unit of
  /// [ScaleSpec.angleUnit].
  final bool showAngleLabels;

  /// The angle between two labels, in degrees, or null for 30° with more of them
  /// when there is room. Labels less than half a degree apart are not drawn.
  final double? angleLabelStep;

  /// Whether an angle whose place on the ring is out of view moves along its ray
  /// to the edge of the plot. It is left out otherwise.
  final bool stickyAngleLabels;

  /// Creates a polar grid configuration.
  const PolarGrid({
    this.color,
    this.lineWidth = 1.0,
    this.lineStyle = PlotLineStyle.solid,
    this.showMinor = true,
    this.minorSubdivisions,
    this.minorColor,
    this.minorLineWidth = 0.75,
    this.showSubMinor = false,
    this.subMinorColor,
    this.subMinorLineWidth = 0.5,
    this.radialLineCount = 12,
    this.concentricSubdivisions,
    this.radialSubdivisions = 2,
    this.showMinorConcentric,
    this.showMinorRadial = true,
    this.showRadiusLabels = true,
    this.showAngleLabels = true,
    this.angleLabelStep,
    this.stickyAngleLabels = false,
  }) : assert(
         minorSubdivisions == null || minorSubdivisions > 0,
         'PolarGrid: `minorSubdivisions` must be > 0 when provided.',
       ),
       assert(radialLineCount > 0, 'PolarGrid: `radialLineCount` must be > 0.'),
       assert(
         concentricSubdivisions == null || concentricSubdivisions > 0,
         'PolarGrid: `concentricSubdivisions` must be > 0 when provided.',
       ),
       assert(
         radialSubdivisions == null || radialSubdivisions > 0,
         'PolarGrid: `radialSubdivisions` must be > 0 when provided.',
       ),
       assert(
         angleLabelStep == null || angleLabelStep > 0,
         'PolarGrid: `angleLabelStep` must be > 0 when provided.',
       );

  /// Polar grid with only major concentric rings and major radial rays.
  static const majorOnly = PolarGrid(
    showMinor: false,
    showMinorConcentric: false,
    showMinorRadial: false,
  );

  /// Polar grid with minor and sub-minor concentric and radial divisions.
  static const detailed = PolarGrid(
    showMinor: true,
    showSubMinor: true,
    showMinorConcentric: true,
    showMinorRadial: true,
  );

  /// Returns a copy with the specified fields replaced.
  PolarGrid copyWith({
    Color? color,
    bool clearColor = false,
    double? lineWidth,
    PlotLineStyle? lineStyle,
    bool? showMinor,
    int? minorSubdivisions,
    bool clearMinorSubdivisions = false,
    Color? minorColor,
    bool clearMinorColor = false,
    double? minorLineWidth,
    bool? showSubMinor,
    Color? subMinorColor,
    bool clearSubMinorColor = false,
    double? subMinorLineWidth,
    int? radialLineCount,
    int? concentricSubdivisions,
    bool clearConcentricSubdivisions = false,
    int? radialSubdivisions,
    bool clearRadialSubdivisions = false,
    bool? showMinorConcentric,
    bool clearShowMinorConcentric = false,
    bool? showMinorRadial,
    bool clearShowMinorRadial = false,
    bool? showRadiusLabels,
    bool? showAngleLabels,
    double? angleLabelStep,
    bool clearAngleLabelStep = false,
    bool? stickyAngleLabels,
  }) => PolarGrid(
    color: clearColor ? null : (color ?? this.color),
    lineWidth: lineWidth ?? this.lineWidth,
    lineStyle: lineStyle ?? this.lineStyle,
    showMinor: showMinor ?? this.showMinor,
    minorSubdivisions: clearMinorSubdivisions
        ? null
        : (minorSubdivisions ?? this.minorSubdivisions),
    minorColor: clearMinorColor ? null : (minorColor ?? this.minorColor),
    minorLineWidth: minorLineWidth ?? this.minorLineWidth,
    showSubMinor: showSubMinor ?? this.showSubMinor,
    subMinorColor: clearSubMinorColor
        ? null
        : (subMinorColor ?? this.subMinorColor),
    subMinorLineWidth: subMinorLineWidth ?? this.subMinorLineWidth,
    radialLineCount: radialLineCount ?? this.radialLineCount,
    concentricSubdivisions: clearConcentricSubdivisions
        ? null
        : (concentricSubdivisions ?? this.concentricSubdivisions),
    radialSubdivisions: clearRadialSubdivisions
        ? null
        : (radialSubdivisions ?? this.radialSubdivisions),
    showMinorConcentric: clearShowMinorConcentric
        ? null
        : (showMinorConcentric ?? this.showMinorConcentric),
    showMinorRadial: clearShowMinorRadial
        ? null
        : (showMinorRadial ?? this.showMinorRadial),
    showRadiusLabels: showRadiusLabels ?? this.showRadiusLabels,
    showAngleLabels: showAngleLabels ?? this.showAngleLabels,
    angleLabelStep: clearAngleLabelStep
        ? null
        : (angleLabelStep ?? this.angleLabelStep),
    stickyAngleLabels: stickyAngleLabels ?? this.stickyAngleLabels,
  );

  @override
  List<Object?> get props => [
    color,
    lineWidth,
    lineStyle,
    showMinor,
    minorSubdivisions,
    minorColor,
    minorLineWidth,
    showSubMinor,
    subMinorColor,
    subMinorLineWidth,
    radialLineCount,
    concentricSubdivisions,
    radialSubdivisions,
    showMinorConcentric,
    showMinorRadial,
    showRadiusLabels,
    showAngleLabels,
    angleLabelStep,
    stickyAngleLabels,
  ];
}

/// Graph-paper grid of filled dots at major Cartesian intersections.
final class DotGrid extends PlotGrid {
  /// Fill color of each dot. When `null`, adapts to the background color.
  final Color? color;

  /// Radius of each dot in logical pixels.
  final double dotRadius;

  /// Creates a dot grid configuration.
  const DotGrid({this.color, this.dotRadius = 1.5})
    : assert(dotRadius >= 0, 'DotGrid: `dotRadius` must be >= 0.');

  /// Returns a copy with the specified fields replaced.
  DotGrid copyWith({
    Color? color,
    bool clearColor = false,
    double? dotRadius,
  }) => DotGrid(
    color: clearColor ? null : (color ?? this.color),
    dotRadius: dotRadius ?? this.dotRadius,
  );

  @override
  List<Object?> get props => [color, dotRadius];
}

/// Triangular isometric grid with three parallel line families at [angle],
/// `angle + π/3`, and `angle + 2π/3` (default `π/6`: 30°, 90°, 150°).
final class IsometricGrid extends PlotGrid {
  /// Color for major isometric lines. When `null`, adapts to background color.
  final Color? color;

  /// Stroke width for major lines in logical pixels.
  final double lineWidth;

  /// Stroke pattern for isometric grid lines.
  final PlotLineStyle lineStyle;

  /// Whether to draw minor subdivisions between major isometric lines.
  final bool showMinor;

  /// Number of subdivisions per major spacing interval.
  final int? minorSubdivisions;

  /// Color for minor lines. When `null`, derived from [color].
  final Color? minorColor;

  /// Stroke width for minor lines in logical pixels.
  final double minorLineWidth;

  /// World-unit spacing between adjacent major lines. When `null`, derives
  /// from the resolved X grid spacing.
  final double? spacing;

  /// Base angle in radians (counter-clockwise) of the three parallel line
  /// families (`angle`, `angle + π/3`, `angle + 2π/3`).
  ///
  /// Defaults to `π/6` (30°), producing standard upright isometric paper
  /// with vertical lines at 90° and diagonals at 30° and 150°. Pass `0`
  /// for a horizontal 0° / 60° / 120° triangular grid.
  final double angle;

  /// Creates an isometric grid configuration.
  const IsometricGrid({
    this.color,
    this.lineWidth = 1.0,
    this.lineStyle = PlotLineStyle.solid,
    this.showMinor = true,
    this.minorSubdivisions,
    this.minorColor,
    this.minorLineWidth = 0.75,
    this.spacing,
    this.angle = math.pi / 6,
  }) : assert(
         minorSubdivisions == null || minorSubdivisions > 0,
         'IsometricGrid: `minorSubdivisions` must be > 0 when provided.',
       ),
       assert(
         spacing == null || (spacing > 0 && spacing != double.infinity),
         'IsometricGrid: `spacing` must be finite and > 0 when provided.',
       ),
       assert(
         angle >= -double.maxFinite && angle <= double.maxFinite,
         'IsometricGrid: `angle` must be finite.',
       );

  /// Returns a copy with the specified fields replaced.
  IsometricGrid copyWith({
    Color? color,
    bool clearColor = false,
    double? lineWidth,
    PlotLineStyle? lineStyle,
    bool? showMinor,
    int? minorSubdivisions,
    bool clearMinorSubdivisions = false,
    Color? minorColor,
    bool clearMinorColor = false,
    double? minorLineWidth,
    double? spacing,
    bool clearSpacing = false,
    double? angle,
  }) => IsometricGrid(
    color: clearColor ? null : (color ?? this.color),
    lineWidth: lineWidth ?? this.lineWidth,
    lineStyle: lineStyle ?? this.lineStyle,
    showMinor: showMinor ?? this.showMinor,
    minorSubdivisions: clearMinorSubdivisions
        ? null
        : (minorSubdivisions ?? this.minorSubdivisions),
    minorColor: clearMinorColor ? null : (minorColor ?? this.minorColor),
    minorLineWidth: minorLineWidth ?? this.minorLineWidth,
    spacing: clearSpacing ? null : (spacing ?? this.spacing),
    angle: angle ?? this.angle,
  );

  @override
  List<Object?> get props => [
    color,
    lineWidth,
    lineStyle,
    showMinor,
    minorSubdivisions,
    minorColor,
    minorLineWidth,
    spacing,
    angle,
  ];
}
