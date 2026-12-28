import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

/// Base class for plot annotations (overlay markers, not data).
///
/// Open so hosts can define custom annotation kinds: register a painter with
/// `PlotRenderers.withAnnotation<T>()` on the plot to make them drawable.
///
/// Subclasses:
/// - [PointAnnotation], [VerticalLineAnnotation],
///   [HorizontalLineAnnotation], [TextAnnotation] — rendered to
///   the canvas by `AnnotationRenderer`.
/// - [LatexAnnotation] — rendered as a Flutter widget via the
///   host-supplied `Plot.latexBuilder`; the canvas renderer
///   silently skips it (no canvas-side state to draw).
///
/// All annotations are drawn on top of the data series and remain
/// fixed in world coordinates (they pan/zoom with the plot).
abstract class PlotAnnotation extends Equatable {
  /// Override color for this annotation.
  final Color? color;

  /// Creates an annotation with optional override [color].
  const PlotAnnotation({this.color});

  @override
  List<Object?> get props => [color];
}

/// A single highlighted point on the plot, drawn as a filled circle.
final class PointAnnotation extends PlotAnnotation {
  /// World-coordinate X position.
  final double x;

  /// World-coordinate Y position.
  final double y;

  /// Radius of the point marker in logical pixels.
  final double radius;

  /// Optional label drawn near the point.
  final String? label;

  /// Style for [label].
  final TextStyle? labelStyle;

  /// Creates a point annotation at `(x, y)`.
  const PointAnnotation({
    required this.x,
    required this.y,
    this.radius = 6.0,
    this.label,
    this.labelStyle,
    super.color,
  });

  /// Returns a copy with the given fields replaced.
  PointAnnotation copyWith({
    double? x,
    double? y,
    double? radius,
    String? label,
    bool clearLabel = false,
    TextStyle? labelStyle,
    bool clearLabelStyle = false,
    Color? color,
    bool clearColor = false,
  }) => PointAnnotation(
    x: x ?? this.x,
    y: y ?? this.y,
    radius: radius ?? this.radius,
    label: clearLabel ? null : (label ?? this.label),
    labelStyle: clearLabelStyle ? null : (labelStyle ?? this.labelStyle),
    color: clearColor ? null : (color ?? this.color),
  );

  @override
  List<Object?> get props => [x, y, radius, label, labelStyle, color];
}

/// A vertical reference line at a given x coordinate, spanning the
/// full plot height.
final class VerticalLineAnnotation extends PlotAnnotation {
  /// World-coordinate X position of the line.
  final double x;

  /// Optional label drawn near the line.
  final String? label;

  /// Style for [label].
  final TextStyle? labelStyle;

  /// Override line width for this line.
  final double? lineWidth;

  /// Optional dash pattern for the line.
  final List<double>? dashPattern;

  /// Creates a vertical line annotation at world `x`.
  const VerticalLineAnnotation({
    required this.x,
    this.label,
    this.labelStyle,
    super.color,
    this.lineWidth,
    this.dashPattern,
  });

  /// Returns a copy with the given fields replaced.
  VerticalLineAnnotation copyWith({
    double? x,
    String? label,
    bool clearLabel = false,
    TextStyle? labelStyle,
    bool clearLabelStyle = false,
    Color? color,
    bool clearColor = false,
    double? lineWidth,
    bool clearLineWidth = false,
    List<double>? dashPattern,
    bool clearDashPattern = false,
  }) => VerticalLineAnnotation(
    x: x ?? this.x,
    label: clearLabel ? null : (label ?? this.label),
    labelStyle: clearLabelStyle ? null : (labelStyle ?? this.labelStyle),
    color: clearColor ? null : (color ?? this.color),
    lineWidth: clearLineWidth ? null : (lineWidth ?? this.lineWidth),
    dashPattern: clearDashPattern ? null : (dashPattern ?? this.dashPattern),
  );

  @override
  List<Object?> get props => [
    x,
    label,
    labelStyle,
    color,
    lineWidth,
    dashPattern,
  ];
}

/// A horizontal reference line at a given y coordinate, spanning the
/// full plot width.
final class HorizontalLineAnnotation extends PlotAnnotation {
  /// World-coordinate Y position of the line.
  final double y;

  /// Optional label drawn near the line.
  final String? label;

  /// Style for [label].
  final TextStyle? labelStyle;

  /// Override line width for this line.
  final double? lineWidth;

  /// Optional dash pattern for the line.
  final List<double>? dashPattern;

  /// Creates a horizontal line annotation at world `y`.
  const HorizontalLineAnnotation({
    required this.y,
    this.label,
    this.labelStyle,
    super.color,
    this.lineWidth,
    this.dashPattern,
  });

  /// Returns a copy with the given fields replaced.
  HorizontalLineAnnotation copyWith({
    double? y,
    String? label,
    bool clearLabel = false,
    TextStyle? labelStyle,
    bool clearLabelStyle = false,
    Color? color,
    bool clearColor = false,
    double? lineWidth,
    bool clearLineWidth = false,
    List<double>? dashPattern,
    bool clearDashPattern = false,
  }) => HorizontalLineAnnotation(
    y: y ?? this.y,
    label: clearLabel ? null : (label ?? this.label),
    labelStyle: clearLabelStyle ? null : (labelStyle ?? this.labelStyle),
    color: clearColor ? null : (color ?? this.color),
    lineWidth: clearLineWidth ? null : (lineWidth ?? this.lineWidth),
    dashPattern: clearDashPattern ? null : (dashPattern ?? this.dashPattern),
  );

  @override
  List<Object?> get props => [
    y,
    label,
    labelStyle,
    color,
    lineWidth,
    dashPattern,
  ];
}

/// Text label placed at a specific (x, y) coordinate in plot space.
final class TextAnnotation extends PlotAnnotation {
  /// World-coordinate X position.
  final double x;

  /// World-coordinate Y position.
  final double y;

  /// The text content to render.
  final String text;

  /// Style for [text].
  final TextStyle? textStyle;

  /// Pixel offset from the anchor point.
  final Offset offset;

  /// Rotation angle in radians (clockwise).
  final double rotation;

  /// Creates a text annotation at `(x, y)` with [text].
  const TextAnnotation({
    required this.x,
    required this.y,
    required this.text,
    this.textStyle,
    this.offset = Offset.zero,
    this.rotation = 0.0,
    super.color,
  });

  /// Returns a copy with the given fields replaced.
  TextAnnotation copyWith({
    double? x,
    double? y,
    String? text,
    TextStyle? textStyle,
    bool clearTextStyle = false,
    Offset? offset,
    double? rotation,
    Color? color,
    bool clearColor = false,
  }) => TextAnnotation(
    x: x ?? this.x,
    y: y ?? this.y,
    text: text ?? this.text,
    textStyle: clearTextStyle ? null : (textStyle ?? this.textStyle),
    offset: offset ?? this.offset,
    rotation: rotation ?? this.rotation,
    color: clearColor ? null : (color ?? this.color),
  );

  @override
  List<Object?> get props => [x, y, text, textStyle, offset, rotation, color];
}

/// A LaTeX-rendered label placed at a specific (x, y) coordinate in
/// plot space.
///
/// Unlike [TextAnnotation] (which uses Flutter's `TextPainter`),
/// `LatexAnnotation` is rendered by an arbitrary widget supplied via
/// `Plot.latexBuilder`. This keeps the plotter core free of any
/// native LaTeX dependency while still letting hosts plug in a
/// renderer of their choice (e.g. `flutter_math_fork`).
///
/// The annotation pans and zooms with the plot: world coordinates
/// are re-mapped to screen coordinates on every viewport change.
final class LatexAnnotation extends PlotAnnotation {
  /// World-coordinate X position of the anchor point.
  final double x;

  /// World-coordinate Y position of the anchor point.
  final double y;

  /// LaTeX source string (e.g. `r'\frac{a}{b}'`).
  final String latex;

  /// Pixel offset applied to the rendered widget, relative to the
  /// world-mapped anchor point. Use negative values to place the
  /// label above/left of the anchor.
  final Offset offset;

  /// Font size passed to [LatexBuilder] in logical pixels.
  final double fontSize;

  /// Optional halo color for contrast against curves, grid lines,
  /// and axes. The plot only passes it on: the host builder draws the
  /// halo. Leave `null` for none.
  final Color? haloColor;

  /// Halo stroke width in logical pixels, forwarded to the
  /// builder. Ignored when [haloColor] is `null`. Defaults
  /// to `3.0` to match plotter's `paintTextWithHalo` for
  /// `TextAnnotation`.
  final double haloWidth;

  /// Rotation in radians, clockwise around the world anchor
  /// `(x, y)` plus [offset]. Default `0.0`.
  final double rotation;

  /// Creates a LaTeX annotation at `(x, y)` rendering [latex].
  const LatexAnnotation({
    required this.x,
    required this.y,
    required this.latex,
    this.offset = Offset.zero,
    this.fontSize = 16,
    super.color,
    this.haloColor,
    this.haloWidth = 3.0,
    this.rotation = 0.0,
  });

  /// Returns a copy with the given fields replaced.
  LatexAnnotation copyWith({
    double? x,
    double? y,
    String? latex,
    Offset? offset,
    double? fontSize,
    Color? color,
    bool clearColor = false,
    Color? haloColor,
    bool clearHaloColor = false,
    double? haloWidth,
    double? rotation,
  }) => LatexAnnotation(
    x: x ?? this.x,
    y: y ?? this.y,
    latex: latex ?? this.latex,
    offset: offset ?? this.offset,
    fontSize: fontSize ?? this.fontSize,
    color: clearColor ? null : (color ?? this.color),
    haloColor: clearHaloColor ? null : (haloColor ?? this.haloColor),
    haloWidth: haloWidth ?? this.haloWidth,
    rotation: rotation ?? this.rotation,
  );

  @override
  List<Object?> get props => [
    x,
    y,
    latex,
    offset,
    fontSize,
    color,
    haloColor,
    haloWidth,
    rotation,
  ];
}

/// Renders a [LatexAnnotation] as a Flutter widget.
///
/// The host supplies one of these to `Plot.latexBuilder`; the plot
/// calls it once per annotation on every rebuild.
typedef LatexBuilder = Widget Function(
  BuildContext context,
  LatexAnnotation annotation,
);
