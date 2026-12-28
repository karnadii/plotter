// Private paint layers used by [Plot]. Split out from plot.dart so
// the main widget file stays focused on layout + state wiring.
//
// Both layers are `StatelessWidget`s that subscribe to a small
// subset of `InteractionHandler` signals via `ListenableBuilder`,
// rebuild on change, and re-paint with the shared [PlotRenderContext].
part of 'plot.dart';

class _StaticPaintLayer extends StatelessWidget {
  final PlotRenderContext ctx;
  final ResolvedConfig config;
  final PanZoom panZoom;
  final PlotFrame? frame;
  final InteractionHandler interactionHandler;
  final List<PlotSeries> Function() highlightedSeriesGetter;
  final double Function() nonSelectedAlphaGetter;
  final ValueListenable<double> highlightValueSignal;

  /// Shared cache so both layers reuse one selection-bearing config.
  final _SelectionConfigCache selectionConfigs;

  /// Pre-merged panning / selection / highlight signals (cached by the
  /// state so a rebuild does not resubscribe).
  final Listenable listenable;

  const _StaticPaintLayer({
    required this.ctx,
    required this.config,
    required this.panZoom,
    required this.frame,
    required this.interactionHandler,
    required this.highlightedSeriesGetter,
    required this.nonSelectedAlphaGetter,
    required this.highlightValueSignal,
    required this.selectionConfigs,
    required this.listenable,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final resolvedConfig = selectionConfigs.resolve(
          config,
          interactionHandler.selectedSeriesSignal.value,
        );
        final isPanning =
            interactionHandler.isPanningSignal.value &&
            resolvedConfig.interaction.deferSeriesUpdateDuringPan;
        PanZoom? seriesViewport;
        PlotRenderContext? seriesCtx;

        if (isPanning) {
          seriesViewport = interactionHandler.gestureStartViewport;
          if (seriesViewport != null) {
            seriesCtx = PlotRenderContext(
              resolvedConfig,
              seriesViewport,
              ctx.size,
            );
          }
        }

        final currentFrame = frame ?? const PlotFrame(series: [], revision: 0);
        final selectedSeries = highlightedSeriesGetter();

        // Keep the established single-series path unchanged. The expensive
        // sibling repaint problem only exists when one frame contains more
        // than one series, and preserving this path keeps static/export
        // compositing and existing repaint contracts byte-for-byte stable.
        final hasBackdrop = resolvedConfig.renderers.hasBackdrop(currentFrame);
        if (currentFrame.series.length <= 1 && !hasBackdrop) {
          return ClipRect(
            child: StaticSeriesCanvas(
              frame: currentFrame,
              config: resolvedConfig,
              panZoom: panZoom,
              seriesViewport: seriesViewport,
              seriesCtx: seriesCtx,
              selectedSeries: selectedSeries,
              nonSelectedAlpha: nonSelectedAlphaGetter(),
              ctx: ctx,
            ),
          );
        }

        Widget seriesLayer(int i) => RepaintBoundary(
          // Keyed by ordinal, not by the sampled object: a pan or an
          // animated series produces a fresh sample every frame, and an
          // object key would tear down and rebuild this element, render
          // object and layer each time. The element persists instead and
          // `StaticPlotPainter.shouldRepaint` compares this layer's
          // sample, so samples that survive a tick (identical objects)
          // keep their rasterized output while an animated sibling
          // changes.
          key: ValueKey<int>(i),
          child: StaticSeriesCanvas(
            // Keep the aggregate frame on every painter so diagnostics,
            // hit testing, and existing callers continue to observe the
            // complete sampled snapshot. [seriesIndex] limits drawing
            // to this layer's ordinal.
            frame: currentFrame,
            config: resolvedConfig,
            panZoom: panZoom,
            seriesViewport: seriesViewport,
            seriesCtx: seriesCtx,
            selectedSeries: selectedSeries,
            nonSelectedAlpha: nonSelectedAlphaGetter(),
            ctx: ctx,
            seriesIndex: i,
            seriesCount: currentFrame.series.length,
          ),
        );
        bool isBackdrop(int i) =>
            hasBackdrop &&
            resolvedConfig.renderers.isBackdrop(currentFrame.series[i]);
        final indices = Iterable<int>.generate(currentFrame.series.length);
        final seriesLayers = <Widget>[
          for (final i in indices)
            if (isBackdrop(i)) seriesLayer(i),
          if (hasBackdrop)
            RepaintBoundary(
              child: ChromeCanvasLayer(
                config: config,
                panZoom: panZoom,
                ctx: ctx,
                pass: PaintPass.front,
              ),
            ),
          for (final i in indices)
            if (!isBackdrop(i)) seriesLayer(i),
        ];

        // Intersections and annotations are frame-level effects and must sit
        // above every series. They are omitted entirely for the common plot
        // case so they cannot wake the static layer during animation.
        if (resolvedConfig.annotations.isNotEmpty ||
            _hasIntersections(currentFrame)) {
          seriesLayers.add(
            RepaintBoundary(
              child: CustomPaint(
                painter: StaticPlotEffectsPainter(
                  frame: currentFrame,
                  config: resolvedConfig,
                  panZoom: panZoom,
                  ctx: ctx,
                  seriesCtx: seriesCtx,
                ),
                size: Size.infinite,
              ),
            ),
          );
        }

        return ClipRect(
          // CustomPaint's canvas isn't clipped to its widget bounds by
          // default, so negative-coord draws (Y-axis labels anchored to
          // the left edge, etc.) bleed past the widget into sibling
          // widgets. ClipRect hard-edges every draw to the plot's
          // allocated rectangle.
          child: Stack(fit: StackFit.expand, children: seriesLayers),
        );
      },
    );
  }

  bool _hasIntersections(PlotFrame frame) => frame.series.any(
    (sampled) =>
        sampled.source.visible &&
        sampled.source.style?.showIntersections == true &&
        sampled is SampledCurveSeries,
  );
}

/// Paints the interactive overlay (crosshair, snap marker, selection rect).
/// The shared [ctx] is computed once per (config, viewport, size) change in
/// the parent; this widget only subscribes to the cursor / snap / selection
/// signals.
class _OverlayPaintLayer extends StatelessWidget {
  final PlotRenderContext ctx;
  final ResolvedConfig config;
  final PanZoom panZoom;
  final InteractionHandler interactionHandler;
  final List<DraggablePoint> draggablePoints;
  final PlotParameters parameters;

  /// Forwarded to the interactive painter so the tangent
  /// renderer can look up the [SampledCurve] for the snap-hit
  /// series.
  final PlotFrame? frame;

  /// Shared cache so both layers reuse one selection-bearing config.
  final _SelectionConfigCache selectionConfigs;

  /// Pre-merged cursor / snap / selection signals (cached by the state).
  final Listenable listenable;

  const _OverlayPaintLayer({
    required this.ctx,
    required this.config,
    required this.panZoom,
    required this.interactionHandler,
    this.draggablePoints = const [],
    this.parameters = PlotParameters.empty,
    this.frame,
    required this.selectionConfigs,
    required this.listenable,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final resolvedConfig = selectionConfigs.resolve(
          config,
          interactionHandler.selectedSeriesSignal.value,
        );
        return CustomPaint(
          painter: InteractiveOverlayPainter(
            config: resolvedConfig,
            panZoom: panZoom,
            crosshairPosition: interactionHandler.mousePositionSignal.value,
            snapResult: interactionHandler.snapResultSignal.value,
            selectionRect: interactionHandler.selectionRect,
            ctx: ctx,
            draggablePoints: draggablePoints,
            parameters: parameters,
            frame: frame,
            hoveredPoi: interactionHandler.hoveredPoi,
            pinnedPois: interactionHandler.pinnedPois,
            isDraggingSnap: interactionHandler.isDraggingSnap,
          ),
          size: Size.infinite,
        );
      },
    );
  }
}
