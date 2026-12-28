import 'package:material_ui/material_ui.dart';

import '../rendering/resolved_config.dart';
import '../rendering/painters/chrome_plot_painter.dart';
import '../rendering/painters/paint_pass.dart';
import '../rendering/painters/plot_painter.dart';
import '../rendering/plot_render_context.dart';
import '../frame/plot_frame.dart';
import '../series/plot_series.dart';
import '../rendering/pan_zoom.dart';
import 'covered_areas.dart';

/// Paints the static chrome (background, grid, axes, tick labels, title).
///
/// Shared by [Plot] and [StaticPlot] so both widgets paint chrome from one
/// implementation. The widget subscribes to nothing: it only rebuilds when
/// its parent recreates it, and [ChromePlotPainter.shouldRepaint]'s
/// value-based context comparison skips repaints for rebuilt-but-unchanged
/// inputs. Callers own the surrounding `RepaintBoundary` and `Semantics`.
class ChromeCanvasLayer extends StatelessWidget {
  /// Pre-built render context for the current viewport and canvas size.
  final PlotRenderContext ctx;

  /// Fully resolved style + interaction configuration.
  final ResolvedConfig config;

  /// Current viewport for the axes / grid.
  final PanZoom panZoom;

  /// Which part of the chrome to draw.
  final PaintPass pass;

  /// Creates a chrome paint layer for [ctx], [config] and [panZoom].
  const ChromeCanvasLayer({
    super.key,
    required this.ctx,
    required this.config,
    required this.panZoom,
    this.pass = PaintPass.all,
  });

  bool get _hasAxisTitle =>
      pass != PaintPass.ground &&
      [
        config.xAxis,
        config.yAxis,
        config.rightYAxis?.style,
      ].any((axis) => axis?.title?.isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: ChromePlotPainter(
        config: config,
        panZoom: panZoom,
        ctx: ctx,
        pass: pass,
        // Only a title has to get out of the way.
        covered: _hasAxisTitle ? CoveredAreas.maybeOf(context) : null,
      ),
      size: Size.infinite,
    );
  }
}

/// Paints one static series layer (curves, annotations, frame effects).
///
/// Shared by the interactive [Plot] static layer and [StaticPlot]. Passing
/// [seriesIndex] / [seriesCount] limits the paint to one ordinal while the
/// aggregate [frame] stays on the painter for diagnostics and hit testing;
/// leaving them null paints the whole frame.
class StaticSeriesCanvas extends StatelessWidget {
  /// Sampled curves and annotation data to render.
  final PlotFrame frame;

  /// Fully resolved style + interaction configuration.
  final ResolvedConfig config;

  /// Current viewport for the axes / grid.
  final PanZoom panZoom;

  /// Pre-built render context for [panZoom] / the paint size.
  final PlotRenderContext? ctx;

  /// Optional separate viewport used when series plot on another axis frame.
  final PanZoom? seriesViewport;

  /// Optional pre-built render context matching [seriesViewport].
  final PlotRenderContext? seriesCtx;

  /// Active series; others are dimmed by [nonSelectedAlpha].
  final List<PlotSeries> selectedSeries;

  /// Alpha multiplier for non-selected series, in `[0, 1]`.
  final double nonSelectedAlpha;

  /// Ordinal of the series painted by this layer, when split per series.
  final int? seriesIndex;

  /// Total series count used to resolve palette colors for [seriesIndex].
  final int? seriesCount;

  /// Which series to draw.
  final PaintPass pass;

  /// Optional child painted above the series (e.g. an expanding box that
  /// gives the `CustomPaint` a size in a static layout).
  final Widget? child;

  /// Creates a static series paint layer for [frame] and [config].
  const StaticSeriesCanvas({
    super.key,
    required this.frame,
    required this.config,
    required this.panZoom,
    this.ctx,
    this.seriesViewport,
    this.seriesCtx,
    this.selectedSeries = const [],
    this.nonSelectedAlpha = 1.0,
    this.seriesIndex,
    this.seriesCount,
    this.pass = PaintPass.all,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: StaticPlotPainter(
        frame: frame,
        config: config,
        panZoom: panZoom,
        seriesViewport: seriesViewport,
        seriesCtx: seriesCtx,
        selectedSeries: selectedSeries,
        nonSelectedAlpha: nonSelectedAlpha,
        ctx: ctx,
        seriesIndex: seriesIndex,
        seriesCount: seriesCount,
        pass: pass,
      ),
      size: Size.infinite,
      child: child,
    );
  }
}
