import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/enums.dart';
import '../resolved_config.dart';
import '../../config/plot_grid.dart';
import '../pan_zoom.dart';
import '../axes/axes_renderer.dart';
import '../grid/grid_renderer.dart';
import 'paint_cache.dart';
import 'paint_pass.dart';
import '../plot_renderers_lookup.dart';
import '../axes/title_renderer.dart';
import '../plot_render_context.dart';

/// Paints the plot "chrome" — every layer that does not depend on sampled
/// series data: background, grid, polar angle labels, axis lines, tick and
/// axis labels, and the title.
///
/// Chrome is pixel-identical across parameter-only animation frames, so it
/// lives in its own [RepaintBoundary] (see `Plot`): while a slider drags or
/// an animation ticks, this painter's [shouldRepaint] answers false and the
/// expensive text layout in the label renderers never re-runs.
///
/// Pair with [StaticPlotPainter], which owns the series / annotation layers
/// and must be composited ABOVE this painter.
class ChromePlotPainter extends CustomPainter {
  /// Test-only paint tap. When non-null, [paint] invokes it before
  /// recording so tests can count actual repaints instead of inferring
  /// them from pixel output. Null in production; the call site is a
  /// single null-checked static read.
  @visibleForTesting
  static void Function()? debugOnPaint;

  /// Fully resolved style + interaction configuration.
  final ResolvedConfig config;

  /// Current viewport for the axes / grid.
  final PanZoom panZoom;

  /// Pre-built render context for [panZoom] / [size]; when omitted the
  /// painter builds one during paint.
  final PlotRenderContext? ctx;

  /// Which part of the chrome to draw.
  final PaintPass pass;

  /// Parts of the canvas under the legend and the buttons, which the axis titles
  /// stay out of.
  final ValueListenable<List<Rect>>? covered;

  /// Creates a painter that draws only the static chrome layers.
  ChromePlotPainter({
    required this.config,
    this.panZoom = const PanZoom(),
    this.ctx,
    this.pass = PaintPass.all,
    this.covered,
  }) : super(repaint: covered);

  @override
  void paint(Canvas canvas, Size size) {
    debugOnPaint?.call();
    try {
      final renderCtx = ctx ?? PlotRenderContext(config, panZoom, size);

      if (pass != PaintPass.front) _paintGround(canvas, size, renderCtx);
      if (pass != PaintPass.ground) _paintFront(canvas, size, renderCtx);
    } catch (e, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: stack,
          library: 'plotter',
          context: ErrorDescription('while painting plot chrome'),
        ),
      );
    }
  }

  void _paintGround(Canvas canvas, Size size, PlotRenderContext renderCtx) {
    final bgPaint = PaintCache.instance.get('chrome.background', Paint.new)
      ..color = config.theme.backgroundColor
      ..style = PaintingStyle.fill;
    canvas.drawRect(Offset.zero & size, bgPaint);
    if (config.grid is! NoGrid) {
      config.renderers.chromeFor(ChromeLayer.grid).render(canvas, renderCtx);
    }
  }

  void _paintFront(Canvas canvas, Size size, PlotRenderContext renderCtx) {
    config.renderers.chromeFor(ChromeLayer.axes).render(canvas, renderCtx);
    if (config.grid is PolarGrid) {
      GridRenderer.drawPolarAngleLabels(canvas, renderCtx);
    }
    config.renderers.chromeFor(ChromeLayer.labels).render(canvas, renderCtx);
    AxesRenderer.drawAxisTitles(
      canvas,
      renderCtx,
      covered: covered?.value ?? const [],
    );
    TitleRenderer.drawTitle(canvas, size, config);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    if (oldDelegate is! ChromePlotPainter) return true;
    if (oldDelegate.config != config) return true;
    if (oldDelegate.panZoom != panZoom) return true;
    // Value-based context comparison: a rebuilt-but-unchanged context
    // (same config, viewport, and canvas size) must not trigger a chrome
    // repaint — this is what keeps mouse-move signal ticks from punching
    // through to the static layer.
    return oldDelegate.ctx != ctx ||
        oldDelegate.pass != pass ||
        oldDelegate.covered != covered;
  }
}
