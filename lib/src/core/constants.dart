import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Centralized constants for plot widget configuration and styling.
///
/// Contains all default values, styling constants, and configuration options
/// used throughout the plot widget. This ensures consistency and makes
/// customization easier by providing a single source of truth.
///
/// This class cannot be instantiated - all values are accessed as static constants.
class PlotConstants {
  PlotConstants._(); // Private constructor to prevent instantiation

  /// Percentage of the viewport range to calculate out-of-bounds.
  /// A value of 0.2 means 20% on all sides (left, right, top, bottom),
  /// providing an invisible buffer so panning doesn't immediately reveal empty space.
  static const double overdrawRatio = 0.2;

  /// Default width for axes lines in pixels.
  static const double defaultAxisLineWidth = 2.0;

  /// Default width for axis tick marks in pixels.
  static const double defaultTickLineWidth = 1.0;

  /// Length of arrowheads on axis endpoints in pixels.
  static const double arrowLength = 10.0;

  /// Width of arrowheads on axis endpoints in pixels.
  static const double arrowWidth = 6.0;

  /// Default color ramp for `HeatmapSeries` when `colors` is null.
  ///
  /// Matplotlib viridis extremes — dark indigo (low) to bright yellow (high),
  /// visible on both light and dark canvases. Shared by `HeatmapSeriesRenderer`
  /// and `ExpressionLegend` so the legend color bar always matches the surface.
  static const List<Color> defaultHeatmapColors = [
    Color(0xFF440154),
    Color(0xFF414487),
    Color(0xFF2A788E),
    Color(0xFF22A884),
    Color(0xFF7AD151),
    Color(0xFFFDE725),
  ];

  /// Corner radius for legend background boxes in pixels.
  static const double legendCornerRadius = 4.0;

  // Label and tick constants
  /// Default font size for axis labels in pixels.
  static const double labelFontSize = 12;

  /// Size of axis tick marks in pixels.
  static const double tickSize = 3.0;

  /// Margin between tick marks and their labels in pixels.
  static const double labelMargin = 8.0;

  // Performance and sampling constants
  /// Base multiplier for determining sampling rate relative to canvas width.
  /// Higher values provide better curve quality at the cost of performance.
  static const int baseSamplingRate = 2;

  /// Maximum number of points to sample when drawing function curves.
  /// Prevents excessive memory usage and performance degradation.
  static const int maxSamplingPoints = 2000;

  /// Cap for parameter-space curves (polar / parametric) whose parameter
  /// range spans multiple cycles (e.g. a 12π rose). A fixed sample count
  /// gives 6× lower density than a single 2π cycle. Capped at 2× the base
  /// sampling count (mirroring the interactive batch-lane prepass cap in
  /// `batch_curve_sampler.dart`) so animated frames stay within budget.
  static const int maxParameterSpaceSamplingPoints = 2400;

  /// Hard cap on points after screen-space refinement of parametric/polar
  /// curves. Twice the base cap leaves headroom to smooth a zoomed-in
  /// stretch without letting a high-frequency sweep blow up the frame.
  static const int maxParameterSpaceRefinedPoints = 4800;

  /// Base-grid scale used while parameters are actively changing.
  ///
  /// `PlotSamplingPhase.interactive` frames are progressive: they use a
  /// coarser base sweep (then screen-space refinement restores detail only
  /// where the curve needs it), and a full-quality `settled` frame follows
  /// once motion stops. Halving the grid keeps an animated multi-curve plot
  /// inside the 16 ms frame budget without lowering resting quality.
  static const double interactiveStepScale = 0.35;

  /// Below this many simultaneously animated curves, [interactiveStepScale]
  /// is used unchanged; above it the per-curve density is scaled down so the
  /// total per-frame sample count stays bounded.
  static const int interactiveSeriesBudgetKnee = 8;

  /// Per-curve density floor for the many-series interactive budget.
  static const double minInteractiveStepScale = 0.15;

  /// Screen-space refinement passes allowed on a progressive frame.
  ///
  /// A coarse interactive grid alone facets high-frequency curves; a small
  /// number of batched midpoint passes restores smoothness adaptively without
  /// paying for full settled resolution on every curve.
  static const int interactiveRefinementPasses = 2;

  /// Floor for an interactive base sweep, so a tiny canvas never collapses
  /// to a handful of straight chords while animating.
  static const int minInteractiveSamplingPoints = 256;

  /// Maximum pixel distance for curve nearest-point search.
  static const double maxCurveSnapDistance = 20.0;

  // Color constants
  /// Default color palette for multiple function plots.
  ///
  /// Used when plotting multiple expressions and no custom colors are specified.
  /// Colors are chosen for good contrast and visual distinction.
  /// No black, white, grey, or brown — those are reserved for axes, grid,
  /// and text so series never blend into the chrome.
  static const List<Color> defaultColorPalette = [
    Color(0xFF2563EB), // blue 600
    Color(0xFFDC2626), // red 600
    Color(0xFF16A34A), // green 600
    Color(0xFFEA580C), // orange 600
    Color(0xFF9333EA), // purple 600
    Color(0xFF0891B2), // cyan 600
    Color(0xFFDB2777), // pink 600
    Color(0xFFD97706), // amber 600
    Color(0xFF4F46E5), // indigo 600
    Color(0xFF0D9488), // teal 600
  ];

  /// Reference dimension (px) used as baseline for responsive scaling.
  static const double referenceDataSize = 400.0;

  /// Min/max multipliers applied to base font sizes.
  static const double minFontScale = 0.9;

  /// Upper clamp for the responsive font-scale multiplier (see
  /// [minFontScale]). Prevents tiny data rects from shrinking
  /// labels below legibility.
  static const double maxFontScale = 1.8;

  /// Returns a font size scaled proportionally to [dataRect]'s shorter side.
  ///
  /// At [referenceDataSize] (400 px) the base is returned unchanged.
  /// The result is clamped between [minFontScale]× and [maxFontScale]×
  /// of [baseFontSize].
  ///
  /// The result isn't rounded: that would make the text jump by a pixel while
  /// the plot is resized.
  static double responsiveFontSize(Rect dataRect, double baseFontSize) {
    // A non-finite or non-positive base would produce a NaN/Infinity font
    // size that TextPainter rejects mid-paint. Fall back to a readable size.
    if (!baseFontSize.isFinite || baseFontSize <= 0) return 12.0;
    final shortSide = math.min(dataRect.width, dataRect.height);
    final scale = (shortSide / referenceDataSize).clamp(
      minFontScale,
      maxFontScale,
    );
    return baseFontSize * scale;
  }

  /// Digits of the same width, so that a number that changes stays in place.
  static const TextStyle steadyDigits = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Applies [opacity] to [color], clamping the result to the 0.0–1.0 range.
  static Color applyOpacity(Color color, double opacity) {
    return color.withValues(alpha: (color.a * opacity).clamp(0.0, 1.0));
  }
}
