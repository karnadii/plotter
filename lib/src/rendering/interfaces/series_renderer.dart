import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../frame/plot_frame.dart';
import 'series_sample_context.dart';
import '../plot_render_context.dart';
import '../../series/snap_result.dart';

export '../../series/snap_result.dart';

/// Strategy interface for drawing one type of [PlotSeries].
///
/// Built-in renderers live in [SeriesRendererRegistry]; a host's own renderer
/// is given to a plot with `Plot(renderers: PlotRenderers(series: {...}))`.
/// The painter picks one by the series' runtime type. [snapTo] is the optional
/// counterpart used by the coordinate readout: it returns
/// the nearest snap point on the curve within a small radius
/// of the mouse, or `null` when no point is close enough.
///
/// **Extension surface.** Custom renderers implement this
/// interface and consume [PlotRenderContext] (re-exported by
/// `package:plotter/plotter.dart` for exactly this reason).
/// The concrete painters (`StaticPlotPainter`,
/// `InteractiveOverlayPainter`) are deliberately NOT exported
/// — they're internal plumbing owned by [Plot] and [StaticPlot].
abstract class SeriesRenderer {
  /// Lets a renderer with no per-instance state be `const`.
  const SeriesRenderer();

  /// Turns a host-defined [series] into its sampled form, so it can take part
  /// in auto-fit, point-of-interest cycling and tapping like a built-in.
  ///
  /// Return a [SampledSeries] subclass that overrides [SampledSeries.xExtent],
  /// [SampledSeries.yExtent] and/or [SampledSeries.pointsOfInterest]; the
  /// default returns `null`, and the sampler then wraps the series in a plain
  /// `SampledRawSeries` (drawn and snappable through this renderer, but
  /// invisible to auto-fit and POIs).
  ///
  /// Only consulted for series types the sampler has no built-in handling
  /// for. With auto-fit on it is called once to read the extents and again for
  /// the fitted frame, so extents must not depend on the visible window, and
  /// the method should be cheap and deterministic. If it throws, the frame
  /// carries an `engineFault` diagnostic and the series falls back to the
  /// plain wrapper.
  SampledSeries? sample(PlotSeries series, SeriesSampleContext context) => null;

  /// Whether [sampled] colours the plot area itself, as a heatmap or filled
  /// contours do.
  ///
  /// Such a series is drawn right above the grid, under the axes, the tick
  /// labels and every other series, wherever it stands in the list.
  bool isBackdrop(SampledSeries sampled) => false;

  /// Draws [series] onto [canvas] using the pre-computed frame projection
  /// and configuration in [ctx], and the assigned palette [color].
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries series,
    Color color,
  );

  /// Whether [canvasPosition] is on the area that [sampled] fills, away from
  /// its outline too.
  ///
  /// A tap there selects the series. The default is `false`, for series that
  /// are only lines or points.
  bool covers(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) => false;

  /// Returns the nearest snap point on the curve within a small
  /// radius of [canvasPosition], or `null` when no point is
  /// close enough. Used by the coordinate readout overlay.
  ///
  /// Default returns `null`; series with a meaningful curve shape
  /// (function, parametric, polar, point, data, contour) override.
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) => null;
}
