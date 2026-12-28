import 'package:material_ui/material_ui.dart';
import 'package:equatable/equatable.dart';

import '../core/enums.dart';
import '../core/validators.dart';

export '../core/enums.dart';

/// Configuration for filling/shading under or over a curve.
final class PlotAreaFill extends Equatable {
  /// Baseline y-value to fill from (default 0.0).
  final double baseline;

  /// Fill color. When null, uses the series color with reduced opacity.
  final Color? fillColor;

  /// Opacity of the fill (0.0–1.0).
  final double fillOpacity;

  /// Creates an area-fill descriptor with the given baseline, color,
  /// and opacity. Throws [ArgumentError] when [baseline] is non-finite
  /// or [fillOpacity] falls outside `[0.0, 1.0]`.
  PlotAreaFill({this.baseline = 0.0, this.fillColor, this.fillOpacity = 0.3}) {
    requireFinite(baseline, 'baseline');
    requireRange01(fillOpacity, 'fillOpacity');
  }

  /// Returns a copy with any subset of fields overridden. Pass `clearFillColor: true`
  /// to explicitly clear [fillColor] back to `null`.
  PlotAreaFill copyWith({
    double? baseline,
    Color? fillColor,
    bool clearFillColor = false,
    double? fillOpacity,
  }) {
    return PlotAreaFill(
      baseline: baseline ?? this.baseline,
      fillColor: clearFillColor ? null : (fillColor ?? this.fillColor),
      fillOpacity: fillOpacity ?? this.fillOpacity,
    );
  }

  /// Equatable fields: baseline, fill color, fill opacity.
  @override
  List<Object?> get props => [baseline, fillColor, fillOpacity];
}

/// Per-series visual style. All fields are nullable; `null` means
/// "inherit from the global [PlotTheme] default".
final class SeriesStyle extends Equatable {
  /// Series line color. When null, uses the palette from
  /// [ResolvedConfig.resolveSeriesColors].
  final Color? color;

  /// Fill color for renderers that paint an enclosed area.
  ///
  /// When null, the renderer uses the resolved series [color]. Function and
  /// contour series keep using their dedicated fill configuration.
  final Color? fillColor;

  /// Fill-opacity override for renderers that paint an enclosed area.
  ///
  /// When null, each renderer keeps its established default opacity.
  final double? fillOpacity;

  /// Stroke width in logical pixels.
  final double? lineWidth;

  /// Dash pattern: alternating draw, skip lengths. `null` = solid.
  final List<double>? dashPattern;

  /// Marker shape for scatter/point series.
  final PointShape? pointShape;

  /// Marker radius in logical pixels.
  final double? pointRadius;

  /// Opacity multiplier (0.0–1.0) for the entire series.
  final double? opacity;

  /// Whether to render dots at points of interest (roots, extrema,
  /// intercepts) for this series.
  ///
  /// Three states, so that styling a series never changes whether it shows
  /// them by accident: `null` (the default) follows
  /// `PlotInteraction.poiVisibility`; `true` shows them when the plot's
  /// visibility allows it for this series; `false` never shows them, whatever
  /// the plot-wide mode. Only paints when `PlotInteraction.enableSnapToCurve` is
  /// on; snapping itself still uses the points either way.
  final bool? showPois;

  /// Whether to render markers at the x-coordinates where this curve
  /// crosses another visible curve sharing the same y-axis. Off by
  /// default. The dots are always visible while it is on.
  final bool showIntersections;

  /// Arrowhead placement on stroked paths (rays, segments, curves).
  /// Defaults to [ArrowDirection.none] so existing plots are unchanged.
  final ArrowDirection arrows;

  /// Optional palette for list-expression series.
  /// When the series declares `expressions` and this field is
  /// non-null, the N-th sub-curve is drawn with the N-th color
  /// (wrapping via `index % length`). When null, the painter
  /// falls back to the per-series palette slot.
  final List<Color>? listColors;

  /// Creates a per-series visual style; any null field inherits from the global [PlotTheme].
  const SeriesStyle({
    this.color,
    this.fillColor,
    this.fillOpacity,
    this.lineWidth,
    this.dashPattern,
    this.pointShape,
    this.pointRadius,
    this.opacity,
    this.arrows = ArrowDirection.none,
    this.showPois,
    this.showIntersections = false,
    this.listColors,
  });

  /// Returns a copy with any subset of fields overridden; pass `clear<Field>: true`
  /// to clear a nullable override back to `null`.
  SeriesStyle copyWith({
    Color? color,
    bool clearColor = false,
    Color? fillColor,
    bool clearFillColor = false,
    double? fillOpacity,
    bool clearFillOpacity = false,
    double? lineWidth,
    bool clearLineWidth = false,
    List<double>? dashPattern,
    bool clearDashPattern = false,
    PointShape? pointShape,
    bool clearPointShape = false,
    double? pointRadius,
    bool clearPointRadius = false,
    double? opacity,
    bool clearOpacity = false,
    ArrowDirection? arrows,
    bool? showPois,
    bool clearShowPois = false,
    bool? showIntersections,
    List<Color>? listColors,
    bool clearListColors = false,
  }) {
    return SeriesStyle(
      color: clearColor ? null : (color ?? this.color),
      fillColor: clearFillColor ? null : (fillColor ?? this.fillColor),
      fillOpacity: clearFillOpacity ? null : (fillOpacity ?? this.fillOpacity),
      lineWidth: clearLineWidth ? null : (lineWidth ?? this.lineWidth),
      dashPattern: clearDashPattern
          ? null
          : _copyDoubles(dashPattern) ?? this.dashPattern,
      pointShape: clearPointShape ? null : (pointShape ?? this.pointShape),
      pointRadius: clearPointRadius ? null : (pointRadius ?? this.pointRadius),
      opacity: clearOpacity ? null : (opacity ?? this.opacity),
      arrows: arrows ?? this.arrows,
      showPois: clearShowPois ? null : (showPois ?? this.showPois),
      showIntersections: showIntersections ?? this.showIntersections,
      listColors: clearListColors
          ? null
          : _copyColors(listColors) ?? this.listColors,
    );
  }

  /// Equatable fields: every visual property on the series.
  @override
  List<Object?> get props => [
    color,
    fillColor,
    fillOpacity,
    lineWidth,
    dashPattern,
    pointShape,
    pointRadius,
    opacity,
    arrows,
    showPois,
    showIntersections,
    listColors,
  ];
}

/// Defensive list copies so a caller-owned list cannot mutate a style
/// after the fact (and vice versa).
List<double>? _copyDoubles(List<double>? values) =>
    values == null ? null : List<double>.of(values);

/// Defensive list copies so a caller-owned list cannot mutate a style
/// after the fact (and vice versa).
List<Color>? _copyColors(List<Color>? values) =>
    values == null ? null : List<Color>.of(values);
