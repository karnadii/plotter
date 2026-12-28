/// Scale type for plot axes.
enum ScaleType {
  /// Standard linear scale.
  linear,

  /// Logarithmic scale (base 10, clamped at 1e-10).
  logarithmic,
}

/// Axis data type.
enum AxisType {
  /// Standard numerical axis.
  numerical,

  /// Date-time axis (values are milliseconds since epoch).
  dateTime,
}

/// Visual style for any stroked plot line — grid spines, axis
/// spines, and any future stroked overlay.
enum PlotLineStyle {
  /// Continuous line (default).
  solid,

  /// Short dashes, e.g. `[4, 4]`.
  dashed,

  /// Short dots, e.g. `[1, 2]`.
  dotted,

  /// Long dashes, e.g. `[8, 4]`.
  longDash,

  /// Alternating dash and dot, e.g. `[6, 2, 1, 2]`.
  dashDot,
}

/// Which end(s) of a stroked path carry an arrowhead: an axis
/// (`AxisStyle.arrows`) or a series (`SeriesStyle.arrows`, e.g. rays and
/// vectors). The default is [none], so plots render unchanged unless arrows are
/// requested.
enum ArrowDirection {
  /// No arrowheads (default).
  none,

  /// Arrowhead only at the positive / forward end of the path.
  positive,

  /// Arrowheads at both ends.
  both,
}

/// Shape of the arrowhead drawn at an axis endpoint.
enum ArrowHeadStyle {
  /// Filled triangle (default).
  triangle,

  /// Open chevron — two strokes forming ">" / "<" / "^" / "v".
  chevron,
}

/// Angle unit for trigonometric functions in tick labels.
enum AngleUnit {
  /// Radians (default). Tick labels use π notation when [AxisStyle.usePiLabels] is set.
  radians,

  /// Degrees. Tick labels are plain numbers.
  degrees,

  /// Degrees, minutes and seconds (e.g. `30°15′12.5″`).
  ///
  /// Zero minutes and seconds are omitted, so exact degrees render as `30°`.
  degreesMinutesSeconds,
}

/// Maps a [PlotLineStyle] to its pixel-level dash pattern. Centralised
/// here so the renderer never hardcodes the magic numbers and a host
/// that constructs its own pattern can follow the same convention.
extension PlotLineStylePattern on PlotLineStyle {
  /// Canonical dash pattern for [PlotLineStyle.dashed] (`[4, 4]`).
  static const List<double> dashedPattern = [4, 4];

  /// Canonical dash pattern for [PlotLineStyle.dotted] (`[1, 2]`).
  static const List<double> dottedPattern = [1, 2];

  /// Canonical dash pattern for [PlotLineStyle.longDash] (`[8, 4]`).
  static const List<double> longDashPattern = [8, 4];

  /// Canonical dash pattern for [PlotLineStyle.dashDot] (`[6, 2, 1, 2]`).
  static const List<double> dashDotPattern = [6, 2, 1, 2];

  /// Pixel-level `dashPattern` consumed by `path_utils.dart`'s
  /// `dashPath()`. `null` for [PlotLineStyle.solid] — solid lines
  /// skip the dash loop entirely (no perf cost).
  List<double>? get dashPattern => switch (this) {
    PlotLineStyle.solid => null,
    PlotLineStyle.dashed => dashedPattern,
    PlotLineStyle.dotted => dottedPattern,
    PlotLineStyle.longDash => longDashPattern,
    PlotLineStyle.dashDot => dashDotPattern,
  };
}

/// Which Y-axis a series maps to.
enum YAxisSide {
  /// Use the primary (left) Y-axis.
  left,

  /// Use the secondary (right) Y-axis.
  right,
}

/// How much of the spine to draw for an axis anchored at the world
/// origin (y=0 for X, x=0 for Y).
enum AxisSpineExtent {
  /// Draw the spine across the full visible range on both sides of the
  /// other axis (default). X axis at y=0 spans dataLeft → dataRight;
  /// Y axis at x=0 spans dataTop → dataBottom.
  full,

  /// Draw the spine only on the positive side of the other axis.
  /// X axis clipped to x=0 → dataRight; Y axis clipped to
  /// dataTop → y=0. When the other axis's zero lies outside the
  /// visible range, the clip expands to the full visible extent.
  positive,
}

/// Point shape for scatter and data series.
enum PointShape {
  /// Filled circle (default).
  circle,

  /// Filled square.
  square,

  /// Filled diamond (rotated square).
  diamond,

  /// Filled triangle pointing up.
  triangle,

  /// Plus / cross shape (two crossed strokes).
  cross,
}

/// Controls when Points of Interest (roots, intercepts, extrema) are rendered.
enum PoiVisibility {
  /// POIs are never shown.
  none,

  /// POIs are permanently visible on the canvas for all series.
  always,

  /// POIs are only visible on the series that is currently selected/highlighted.
  onSelected,
}

/// Comparison / relational operator for an implicit equation or inequality.
enum ImplicitOperator {
  /// Equality relation (`lhs = rhs`).
  equals,

  /// Strict less-than inequality (`lhs < rhs`).
  less,

  /// Less-than-or-equal inequality (`lhs <= rhs`).
  lessEqual,

  /// Strict greater-than inequality (`lhs > rhs`).
  greater,

  /// Greater-than-or-equal inequality (`lhs >= rhs`).
  greaterEqual;

  /// Canonical symbol string for this operator (`'='`, `'<'`, `'<='`, `'>'`, `'>='`).
  String get symbol => switch (this) {
    ImplicitOperator.equals => '=',
    ImplicitOperator.less => '<',
    ImplicitOperator.lessEqual => '<=',
    ImplicitOperator.greater => '>',
    ImplicitOperator.greaterEqual => '>=',
  };

  /// Whether this operator represents a strict inequality (`<` or `>`).
  bool get isStrict =>
      this == ImplicitOperator.less || this == ImplicitOperator.greater;
}

/// Built-in plot chrome rendering pass slots replaceable via
/// `PlotRenderers.withChrome`.
enum ChromeLayer {
  /// Background grid lines and polar web.
  grid,

  /// Axis lines, ticks, and arrowheads.
  axes,

  /// Tick labels along the axes.
  labels,
}
