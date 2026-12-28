// Built-in series renderers. This table is read-only: host-defined series are
// drawn through the per-plot `PlotRenderers` (`Plot(renderers: ...)`), which
// has no cross-plot leakage and no global state to reset between tests.

import '../../series/plot_series.dart';
import '../series_renderers/angle_series_renderer.dart';
import '../series_renderers/arc_series_renderer.dart';
import '../series_renderers/bar_chart_series_renderer.dart';
import '../series_renderers/bezier_series_renderer.dart';
import '../series_renderers/box_plot_series_renderer.dart';
import '../series_renderers/circle_series_renderer.dart';
import '../series_renderers/complex_point_series_renderer.dart';
import '../series_renderers/conic_series_renderer.dart';
import '../series_renderers/contour_series_renderer.dart';
import '../series_renderers/data_series_renderer.dart';
import '../series_renderers/dotplot_series_renderer.dart';
import '../series_renderers/ellipse_series_renderer.dart';
import '../series_renderers/frequency_polygon_series_renderer.dart';
import '../series_renderers/function_series_renderer.dart';
import '../series_renderers/heatmap_series_renderer.dart';
import '../series_renderers/histogram_series_renderer.dart';
import '../series_renderers/image_series_renderer.dart';
import '../series_renderers/implicit_series_renderer.dart';
import '../series_renderers/line_series_renderer.dart';
import '../series_renderers/number_line_series_renderer.dart';
import '../series_renderers/parametric_series_renderer.dart';
import '../series_renderers/point_series_renderer.dart';
import '../series_renderers/polar_series_renderer.dart';
import '../series_renderers/polygon_series_renderer.dart';
import '../series_renderers/rectangle_series_renderer.dart';
import '../series_renderers/regression_series_renderer.dart';
import '../series_renderers/region_between_series_renderer.dart';
import '../series_renderers/slope_field_series_renderer.dart';
import '../series_renderers/table_series_renderer.dart';
import '../series_renderers/text_series_renderer.dart';
import '../series_renderers/vector_field_series_renderer.dart';
import '../series_renderers/vector_series_renderer.dart';
import 'series_renderer.dart';

/// Read-only table mapping the built-in [PlotSeries] subtypes to their
/// [SeriesRenderer].
///
/// Every built-in subtype is registered exhaustively. A host-defined series is
/// not here: give it a renderer with `PlotRenderers` on the plot that draws it,
/// which also overrides a built-in for that plot alone.
abstract final class SeriesRendererRegistry {
  static final Map<Type, SeriesRenderer> _builtIns = <Type, SeriesRenderer>{
    FunctionSeries: FunctionSeriesRenderer(),
    ParametricSeries: ParametricSeriesRenderer(),
    PolarSeries: PolarSeriesRenderer(),
    ImplicitSeries: ImplicitSeriesRenderer(),
    ContourSeries: ContourSeriesRenderer(),
    NumberLineSeries: NumberLineSeriesRenderer(),
    ImageSeries: ImageSeriesRenderer(),
    VectorFieldSeries: VectorFieldSeriesRenderer(),
    VectorSeries: VectorSeriesRenderer(),
    HeatmapSeries: HeatmapSeriesRenderer(),
    BoxPlotSeries: BoxPlotSeriesRenderer(),
    SlopeFieldSeries: SlopeFieldSeriesRenderer(),
    BarChartSeries: BarChartSeriesRenderer(),
    HistogramSeries: HistogramSeriesRenderer(),
    FrequencyPolygonSeries: FrequencyPolygonSeriesRenderer(),
    DotPlotSeries: DotPlotSeriesRenderer(),
    RegressionSeries: RegressionSeriesRenderer(),
    RegionBetweenSeries: RegionBetweenSeriesRenderer(),
    TableSeries: TableSeriesRenderer(),
    ComplexPointSeries: ComplexPointSeriesRenderer(),
    PointSeries: PointSeriesRenderer(),
    DataSeries: DataSeriesRenderer(),
    TextSeries: const TextSeriesRenderer(),
    SegmentSeries: const LineSeriesRenderer(),
    LineSeries: const LineSeriesRenderer(),
    RaySeries: const LineSeriesRenderer(),
    CircleSeries: const CircleSeriesRenderer(),
    EllipseSeries: const EllipseSeriesRenderer(),
    ConicSeries: const ConicSeriesRenderer(),
    RectangleSeries: const RectangleSeriesRenderer(),
    ArcSeries: const ArcSeriesRenderer(),
    PolygonSeries: PolygonSeriesRenderer(),
    BezierSeries: BezierSeriesRenderer(),
    AngleSeries: const AngleSeriesRenderer(),
  };

  /// Returns the built-in renderer for [series]'s runtime subtype, or `null`
  /// when it has none (a host-defined series).
  static SeriesRenderer? rendererFor(PlotSeries series) =>
      _builtIns[series.runtimeType];

  /// Whether [T] has a built-in renderer. Exposed for exhaustiveness guards.
  static bool hasBuiltIn<T extends PlotSeries>() => _builtIns.containsKey(T);

  /// The registered built-in subtypes (used by guard tests).
  static Iterable<Type> get builtInTypes => _builtIns.keys;
}
