part of 'plot_painter.dart';

/// Paints frame-level effects that must remain above all per-series layers.
///
/// Interactive plots use this only when annotations or curve intersections
/// are enabled, keeping parameter-independent series boundaries isolated from
/// frame-level updates.
class StaticPlotEffectsPainter extends CustomPainter {
  /// Full sampled frame used for intersections.
  final PlotFrame frame;

  /// Fully resolved plot configuration.
  final ResolvedConfig config;

  /// Current viewport used when [ctx] is not supplied.
  final PanZoom panZoom;

  /// Optional pre-built projection context.
  final PlotRenderContext? ctx;

  /// Optional series projection context used for frame-level intersections
  /// while a gesture temporarily defers series updates.
  final PlotRenderContext? seriesCtx;

  /// Creates a painter for annotations and frame-level intersection markers.
  StaticPlotEffectsPainter({
    required this.frame,
    required this.config,
    this.panZoom = const PanZoom(),
    this.ctx,
    this.seriesCtx,
  });

  @override
  void paint(Canvas canvas, Size size) => _guardPaint(
    canvas,
    'crossing points and annotations',
    () => _doPaint(canvas, size),
  );

  void _doPaint(Canvas canvas, Size size) {
    final renderCtx = ctx ?? PlotRenderContext(config, panZoom, size);
    final intersectionCtx = seriesCtx ?? renderCtx;
    canvas.save();
    canvas.clipRect(renderCtx.dataRect);

    // Intersections use the deferred series context and belong under the
    // corrective transform; annotations use the live render context and
    // must be drawn outside it (deferred-pan drift).
    canvas.save();
    _applySeriesTransform(canvas, renderCtx, intersectionCtx);
    StaticPlotPainter.drawIntersections(canvas, frame, intersectionCtx);
    canvas.restore(); // end series transform

    if (config.annotations.isNotEmpty) {
      AnnotationRenderer.drawAnnotations(canvas, renderCtx);
    }
    canvas.restore(); // end data-rect clip
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    if (oldDelegate is StaticPlotEffectsPainter) {
      return oldDelegate.frame != frame ||
          oldDelegate.config != config ||
          oldDelegate.panZoom != panZoom ||
          oldDelegate.seriesCtx != seriesCtx ||
          oldDelegate.ctx != ctx;
    }
    return true;
  }
}

/// Runs [paint] and reports an error in it as one of [what], leaving [canvas]
/// as it was, so that the rest of the plot still paints.
void _guardPaint(Canvas canvas, String what, VoidCallback paint) {
  final saves = canvas.getSaveCount();
  try {
    paint();
  } catch (e, stack) {
    canvas.restoreToCount(saves);
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: e,
        stack: stack,
        library: 'plotter',
        context: ErrorDescription('while painting $what'),
      ),
    );
  }
}

/// Keeps stale sampled series aligned with the live gesture viewport while a
/// plot defers re-sampling during a pan or zoom gesture.
void _applySeriesTransform(
  Canvas canvas,
  PlotRenderContext renderCtx,
  PlotRenderContext seriesCtx,
) {
  if (seriesCtx == renderCtx) return;

  final scaleX = seriesCtx.worldRangeX == 0
      ? 1.0
      : renderCtx.worldRangeX / seriesCtx.worldRangeX;
  final scaleY = seriesCtx.worldRangeY == 0
      ? 1.0
      : renderCtx.worldRangeY / seriesCtx.worldRangeY;
  // NaN/Inf ranges (degenerate contexts) would scale the whole frame
  // into garbage via canvas.scale(NaN) — skip the transform instead.
  if (!scaleX.isFinite || !scaleY.isFinite || scaleX == 0 || scaleY == 0) {
    return;
  }

  canvas.translate(
    renderCtx.mapX(0.0),
    renderCtx.mapYForAxis(0.0, YAxisSide.left),
  );
  canvas.scale(1.0 / scaleX, 1.0 / scaleY);
  canvas.translate(
    -seriesCtx.mapX(0.0),
    -seriesCtx.mapYForAxis(0.0, YAxisSide.left),
  );
}
