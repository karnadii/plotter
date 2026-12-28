// Series type hierarchy.
//
// One file per concrete series subtype, all `part of` this library
// so the base class and every subtype share one library. The barrel
// (`plotter.dart`) re-exports this library, so consumers see every
// series class via `package:plotter/plotter.dart` exactly as before.
//
// Adding a new series subtype:
//   1. Add a new `*_series.dart` file in this directory.
//   2. Add a `part 'new_series.dart';` line below.
//   3. Implement `extends PlotSeries` in the part file.
//   4. Implement a `SeriesRenderer` and add it to the built-in table in
//      `series_renderer_registry.dart`.
// Hosts define their own series the same way, without touching lib/, and pass
// the renderer with `Plot(renderers: PlotRenderers(series: {...}))`.

import 'dart:math';
import 'dart:ui' as ui;

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import '../config/drag_mode.dart';
import '../config/draggable_point.dart';
import '../core/plot_conic.dart';
import '../core/plot_transform.dart';
import '../core/validators.dart';
import '../core/plot_number_formatter.dart';
import 'plot_point.dart';
import 'series_style.dart';

part 'bar_chart_series.dart';
part 'box_plot_series.dart';
part 'contour_series.dart';
part 'data_series.dart';
part 'dotplot_series.dart';
part 'regression_series.dart';
part 'table_series.dart';
part 'complex_point_series.dart';
part 'frequency_polygon_series.dart';
part 'function_series.dart';
part 'region_between_series.dart';
part 'angle_series.dart';
part 'arc_series.dart';
part 'bezier_series.dart';
part 'circle_series.dart';
part 'conic_series.dart';
part 'ellipse_series.dart';
part 'line_series.dart';
part 'polygon_series.dart';
part 'ray_series.dart';
part 'rectangle_series.dart';
part 'segment_series.dart';
part 'shape_series.dart';
part 'heatmap_series.dart';
part 'histogram_series.dart';
part 'image_series.dart';
part 'implicit_series.dart';
part 'number_line_series.dart';
part 'slope_field_series.dart';
part 'parametric_series.dart';
part 'point_series.dart';
part 'polar_series.dart';
part 'text_series.dart';
part 'vector_field_series.dart';
part 'vector_series.dart';

/// Base type for any data that can be drawn by a [Plot].
///
/// `PlotSeries` is an open `abstract class`: hosts may define their own
/// series subtypes and make them drawable by giving the plot a renderer with
/// `PlotRenderers(series: {T: renderer})`. The built-in subtypes are
/// [FunctionSeries], [ParametricSeries],
/// [PolarSeries], [ImplicitSeries], [ContourSeries],
/// [NumberLineSeries], [ImageSeries], [SlopeFieldSeries],
/// [BoxPlotSeries], [HeatmapSeries], [VectorFieldSeries],
/// [VectorSeries], [PointSeries], [DataSeries], [TextSeries],
/// [BarChartSeries], [HistogramSeries], [DotPlotSeries],
/// [FrequencyPolygonSeries], [RegressionSeries], [TableSeries],
/// [ComplexPointSeries], [SegmentSeries], [LineSeries], [RaySeries],
/// [CircleSeries], [EllipseSeries], [RectangleSeries], [ArcSeries],
/// [PolygonSeries], [BezierSeries], [AngleSeries], [ConicSeries] and
/// [RegionBetweenSeries].
/// Built-in subsystems use exhaustive switches over
/// these known subtypes with a fail-soft default for host-defined ones.
///
/// All series carry an optional human-readable [label] (used in
/// the legend and the snap readout), a per-series [SeriesStyle]
/// for visual overrides, an optional [color] (overrides the
/// palette), and a [yAxis] side which selects between the left
/// and right Y axes.
///
/// A subclass whose formula says what it is overrides [defaultLabel].
@immutable
abstract class PlotSeries extends Equatable {
  /// Optional human-readable label shown in the legend and snap readout.
  final String? label;

  /// Per-series visual overrides (color, stroke, fill, etc.).
  final SeriesStyle? style;

  /// Which Y axis (left or right) this series is bound to.
  final YAxisSide yAxis;

  /// Whether the series appears in the legend overlay.
  final bool showInLegend;

  /// Optional stable identity, in the spirit of a widget `Key`.
  ///
  /// Give a series an [id] when the host needs to keep treating it as the same
  /// series across edits: selection and the legend follow the [id] even when
  /// the expression changes or an equal copy is rebuilt every frame. Without
  /// one, a series is matched by value (`==`), so two identical series are
  /// indistinguishable. Ids must be unique within a [PlotSpec]; an `assert`
  /// reports a duplicate in debug builds. It participates in equality, so two
  /// series that differ only in [id] are different series.
  ///
  /// The palette colour is still assigned by position, not by [id]: pin
  /// `style.color` to keep a colour fixed across reordering or removal.
  final Object? id;

  /// Whether the series is drawn and interactive. A hidden series keeps its
  /// place in the spec (and its palette slot), so toggling it never recolours
  /// Visible state.
  final bool visible;

  /// Shared tail of every subtype's [props]: the six base series
  /// fields in canonical order. Subtypes spread this at the end of
  /// their own `props` (`[...ownFields, ...baseProps]`) so equality
  /// covers every stored field exactly once. Reordering relative to
  /// the old per-class tails changes `hashCode` but not `==`.
  List<Object?> get baseProps => [
    label,
    style,
    yAxis,
    showInLegend,
    id,
    visible,
  ];

  /// Creates a series; merges [color], [lineWidth], and [dashPattern]
  /// shortcuts into [style]. When both are given, the shortcuts win
  /// over the matching [style] fields; the [dashPattern] list is
  /// defensively copied.
  PlotSeries({
    this.label,
    SeriesStyle? style,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    this.yAxis = YAxisSide.left,
    this.showInLegend = true,
    this.id,
    this.visible = true,
  }) : style = _mergeStyle(style, color, lineWidth, dashPattern);

  /// What names the series when it has no [label], such as its formula. [index]
  /// is its place among the series.
  ///
  /// Without one, `PlotLocalizations.seriesName` counts, in the language of the
  /// reader: `Circle 3`.
  String? defaultLabel(int index) => null;

  /// This series after [transform], or `null` when it can't be moved, as a curve
  /// that a formula describes.
  ///
  /// Shapes, points, data, vectors, texts and pictures can. Points and sizes that
  /// follow parameters still do. A text or a picture isn't mirrored itself, only
  /// its place is.
  ///
  /// The result has the same [id], so it stays selected. With another [id] it is
  /// a copy next to this one.
  ///
  /// Apply a drag to the series as it was when the drag began, and not to the
  /// result of the last move: rounding would add up, and so would formulas.
  PlotSeries? transformedBy(PlotTransform transform, {Object? id}) => null;

  /// Whether [other] is this same series for selection, highlighting and the
  /// legend. The one rule everything uses:
  ///
  /// * the same instance is always the same series;
  /// * if either has an [id], they match exactly when the ids are equal, so a
  ///   series stays selected while its expression is edited;
  /// * with no ids, they match when they are value-equal (`==`), so a host that
  ///   rebuilds equal series every frame keeps its selection. Identical
  ///   copies are then indistinguishable; give them ids to tell them apart.
  bool sameSeriesAs(PlotSeries? other) {
    if (other == null) return false;
    if (identical(this, other)) return true;
    if (id != null || other.id != null) return id == other.id;
    return this == other;
  }

  static SeriesStyle? _mergeStyle(
    SeriesStyle? base,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
  ) {
    if (color == null && lineWidth == null && dashPattern == null) return base;
    // Copy the caller-owned pattern: without this, mutating the original
    // list after construction would silently restyle the series.
    // [SeriesStyle.copyWith] copies again, so the stored list is never
    // aliased to the caller.
    final patternCopy = dashPattern == null
        ? null
        : List<double>.of(dashPattern);
    return (base ?? const SeriesStyle()).copyWith(
      color: color,
      lineWidth: lineWidth,
      dashPattern: patternCopy,
    );
  }
}
