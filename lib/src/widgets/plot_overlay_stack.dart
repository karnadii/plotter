// Overlay composition for [Plot]. Split out from plot.dart so the main
// widget file stays focused on lifecycle, sampling and gesture wiring.
//
// This is a `part of 'plot.dart'`, so the extension below reaches the
// private state fields directly. The composition is intentionally kept
// verbatim: every overlay subscribes to its own narrow set of signals,
// which is what keeps cursor traffic from resampling or repainting the
// chrome/static layers (pinned by the rebuild-scope guards).
part of 'plot.dart';

extension _PlotOverlayStackExt on _PlotState {
  /// Builds the ordered overlay children of the plot's root [Stack].
  ///
  /// Layers are added back-to-front: painted chrome/static/overlay layers,
  /// then text/LaTeX/image layers, then the cursor-scoped chrome widgets
  /// (trace, dock, legend, help), host-supplied overlays, the pinch-zoom
  /// readout and finally the sampling indicator. The last child paints on
  /// top. Change this order only with a matching small-canvas widget test.
  List<Widget> buildOverlayStack({
    required Size canvasSize,
    required EdgeInsets pad,
    required bool minimal,
    required PlotFrame? frame,
  }) {
    final isFullscreen = _FullscreenPlotScope.of(context, widget) != null;
    // Filter `TextSeries` that opted into the widget path via
    // `widgetOverlay: true`. Cheap (one linear pass over the
    // spec) and only runs per rebuild.
    final widgetTextSeries = <TextSeries>[
      for (final s in widget.spec.series)
        if (s is TextSeries && s.widgetOverlay && s.visible) s,
    ];
    final textSeriesBuilder = widget.textSeriesBuilder;

    // Same idea for interactive ImageSeries — only built when
    // at least one image opted into the editor.
    final interactiveImages = <ImageSeries>[
      for (final s in widget.spec.series)
        if (s is ImageSeries && s.interactive && s.visible) s,
    ];

    final stackChildren = <Widget>[
      // Chrome + static painters and legends subscribe to
      // config/viewport/selection/highlight only. Cursor signals
      // (mouse, hover, snap) rebuild JUST the overlay + trace via
      // the inner ListenableBuilder below — mouse moves used to
      // rebuild this whole subtree. The overlay paint layer
      // self-subscribes internally, so the parent only passes it
      // the shared ctx; the trace reads its signal values inside
      // the inner builder.
      ListenableBuilder(
        listenable: _viewportConfigListenable,
        builder: (context, _) {
          final config = _viewportManager.configSignal.value;
          final viewport = _viewportManager.panZoomSignal.value;
          final clamped = PanZoom.clamp(viewport, config);
          final ctx = PlotRenderContext(config, clamped, canvasSize);
          _lastRenderContext = ctx;

          // Built once per outer build (config/viewport/frame):
          // the inner readout builder below captures this
          // instance so selection/snap/POI updates re-emit
          // only the Semantics value — the identical child
          // short-circuits the chrome element rebuild and the
          // painter instance (and its identity, pinned by the
          // rebuild-scope guard) survives cursor traffic.
          final chrome = RepaintBoundary(
            child: ChromeCanvasLayer(
              ctx: ctx,
              config: config,
              panZoom: viewport,
              // A heatmap goes under the axes, see [_StaticPaintLayer].
              pass: frame != null && config.renderers.hasBackdrop(frame)
                  ? PaintPass.ground
                  : PaintPass.all,
            ),
          );

          return Stack(
            children: [
              _speaking(ctx, frame, chrome),
              RepaintBoundary(
                child: _StaticPaintLayer(
                  ctx: ctx,
                  config: config,
                  panZoom: viewport,
                  frame: frame,
                  interactionHandler: _interactionHandler,
                  highlightedSeriesGetter: () => highlightedSeries,
                  nonSelectedAlphaGetter: () => nonSelectedAlpha,
                  highlightValueSignal: seriesHighlightValueSignal,
                  selectionConfigs: _selectionConfigs,
                  listenable: _staticLayerListenable,
                ),
              ),
              RepaintBoundary(
                child: _OverlayPaintLayer(
                  ctx: ctx,
                  config: config,
                  panZoom: viewport,
                  interactionHandler: _interactionHandler,
                  draggablePoints: widget.draggablePoints,
                  parameters: widget.parameters,
                  frame: frame,
                  selectionConfigs: _selectionConfigs,
                  listenable: _overlayLayerListenable,
                ),
              ),
              if (widget.latexBuilder != null &&
                  config.annotations.any((a) => a is LatexAnnotation))
                RepaintBoundary(
                  child: LatexAnnotationLayer(
                    annotations: config.annotations,
                    ctx: ctx,
                    builder: widget.latexBuilder,
                  ),
                ),
              if (textSeriesBuilder != null && widgetTextSeries.isNotEmpty)
                RepaintBoundary(
                  child: TextSeriesWidgetLayer(
                    widgetSeries: widgetTextSeries,
                    frame: frame,
                    ctx: ctx,
                    builder: textSeriesBuilder,
                  ),
                ),
              if (interactiveImages.isNotEmpty)
                RepaintBoundary(
                  child: ImageEditorOverlay(
                    interactiveImages: interactiveImages,
                    frame: frame,
                    ctx: ctx,
                    onPositionChanged: widget.onImagePositionChanged,
                  ),
                ),
              if (!minimal) ...[
                // Cursor-scoped: mouse/hover/snap signals rebuild
                // only the trace. Chrome, static, dock, and latex
                // layers above are untouched by cursor moves; they
                // rebuild on config/viewport/selection/highlight
                // instead. Missing a subscription here = stale
                // trace, so this set must stay exactly the signals
                // CoordinateReadout reads (mouse, hover, snap).
                _traceMemo.resolve(
                  [
                    _viewportManager,
                    _interactionHandler,
                    pad,
                    _resolvedConfig.theme.coordinateReadout.position,
                    // The readout maps the cursor through ctx and shows the
                    // zoom level, so it must follow the viewport while the
                    // mouse is over the plot. With no mouse over (touch, or
                    // the cursor elsewhere) it renders nothing, so the whole
                    // subtree can be skipped on pan/zoom frames.
                    if (_interactionHandler.isMouseOverSignal.value) ...[
                      ctx,
                      viewport,
                    ],
                  ],
                  () => ListenableBuilder(
                    listenable: _traceListenable,
                    builder: (context, _) {
                      // Read config/viewport/ctx live: when this subtree is
                      // reused across frames the values captured by the
                      // enclosing build may be stale.
                      return PositionedOverlay(
                        position:
                            _resolvedConfig.theme.coordinateReadout.position,
                        inset: pad,
                        // Hover moves repaint only the readout pill, not the
                        // layer shared with the dock, legend and host.
                        child: RepaintBoundary(
                          child: _BlockGestures(
                            child: CoordinateReadout(
                              config: _viewportManager.configSignal.value,
                              panZoom: _viewportManager.panZoomSignal.value,
                              ctx: _lastRenderContext ?? ctx,
                              mousePosition:
                                  _interactionHandler.mousePositionSignal.value,
                              isMouseOver:
                                  _interactionHandler.isMouseOverSignal.value,
                              snapResult:
                                  _interactionHandler.snapResultSignal.value,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              if (!minimal) _spokenPoi(ctx),
              if (config.interaction.enableKeyboard &&
                  widget.draggablePoints.isNotEmpty)
                _pointHandles(ctx, frame),
              if (widget.dockItems?.isNotEmpty ??
                  (!minimal || config.effectiveShowFitButton || isFullscreen))
                _dockMemo.resolve(
                  [
                    _viewportManager,
                    config,
                    pad,
                    _resolvedConfig.theme.controlDock.position,
                    isFullscreen,
                    widget.dockItems,
                    // The dock only reads the viewport for these three
                    // coarse facts; keying on them (not the viewport) keeps
                    // the buttons from rebuilding on every pan/zoom frame.
                    canZoomIn(config, viewport),
                    canZoomOut(config, viewport),
                    _canReset,
                  ],
                  () => PositionedOverlay(
                    position: _resolvedConfig.theme.controlDock.position,
                    inset: pad,
                    child: _BlockGestures(
                      child: ControlDock(
                        config: config,
                        panZoom: viewport,
                        isFullscreen: isFullscreen,
                        cursorSignal: _interactionHandler.cursorSignal,
                        onZoomIn: _viewportManager.zoomIn,
                        onZoomOut: _viewportManager.zoomOut,
                        // Reset restores the home bounds (not just
                        // identity pan/zoom), so it must go through
                        // the PlotState verb rather than the manager.
                        onResetView: resetViewport,
                        onFitToData: fitToData,
                        resetEnabled: _canReset,
                        onToggleFullscreen: _toggleFullscreen,
                        onToggleHelp: _toggleHelp,
                        customItems: widget.dockItems,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ];

    if (!minimal) {
      // Heatmap / vector-field legends read live colour-scale ranges from the
      // sampled frame; every other legend is frame-independent and can be
      // reused across pan/zoom frames.
      final legendNeedsFrame = widget.spec.series.any(
        (s) => s is HeatmapSeries || s is VectorFieldSeries,
      );
      stackChildren.add(
        _legendMemo.resolve(
          [
            _viewportManager,
            _interactionHandler,
            pad,
            _resolvedConfig.theme.legend.position,
            widget.spec.series,
            widget.legendLabelBuilder,
            if (legendNeedsFrame) _frame,
          ],
          () => PositionedOverlay(
            position: _resolvedConfig.theme.legend.position,
            inset: pad,
            child: ListenableBuilder(
              listenable: _legendListenable,
              builder: (context, _) {
                final config = _viewportManager.configSignal.value;
                return _BlockGestures(
                  child: ExpressionLegend(
                    config: config,
                    series: widget.spec.series,
                    selectedSeries:
                        _interactionHandler.selectedSeriesSignal.value,
                    highlightedSeries: highlightedSeries,
                    nonSelectedAlpha: nonSelectedAlpha,
                    onSeriesTap: (s) => _interactionHandler.toggleSeries(s),
                    frame: _frame,
                    labelBuilder: widget.legendLabelBuilder,
                  ),
                );
              },
            ),
          ),
        ),
      );
    }

    // The overlays of the app lie on the built-in ones. Each is built again
    // whenever the view changes.
    if (widget.overlays.isNotEmpty) {
      stackChildren.add(
        ListenableBuilder(
          listenable: _viewportConfigListenable,
          builder: (context, _) {
            final config = _viewportManager.configSignal.value;
            final plot = PlotOverlayContext(
              view: PlotRenderContext(
                config,
                PanZoom.clamp(_viewportManager.panZoomSignal.value, config),
                canvasSize,
              ),
              frame: frame,
              pointer: _interactionHandler.mousePositionSignal,
              activePoi: _interactionHandler.selectedPoiSignal,
              clearPoiSelection: _interactionHandler.clearPoiSelection,
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                for (final overlay in widget.overlays)
                  overlay.build(context, plot),
              ],
            );
          },
        ),
      );
    }

    if (!minimal) {
      // The help lies on everything else, also on the overlays of the app.
      stackChildren.add(
        ListenableBuilder(
          listenable: _showHelp,
          builder: (context, _) {
            if (!_showHelp.value) return const SizedBox.shrink();
            return Positioned.fill(
              child: HelpOverlay(
                config: _resolvedConfig,
                onClose: () => _showHelp.value = false,
                showUndoRedo: _interactionHandler.onUndoRedo != null,
                showDraggablePoints: widget.draggablePoints.isNotEmpty,
              ),
            );
          },
        ),
      );
    }

    // Live pinch zoom indicator. Sits above all other overlays
    // (last child = topmost in the Stack) so fingers never
    // cover the readout. Hidden when the user isn't pinching.
    if (!minimal) {
      // The pill only reads the zoom level while a pinch is active, so key
      // on it only then; an idle overlay is skipped on pan/zoom frames.
      final pinching = _interactionHandler.isPinchingSignal.value;
      stackChildren.add(
        _pinchMemo.resolve(
          [
            _interactionHandler,
            _resolvedConfig.theme.pinchZoomOverlay,
            canvasSize,
            if (pinching) _viewportManager.panZoom.zoom,
          ],
          () => PinchZoomOverlay(
            interactionHandler: _interactionHandler,
            panZoom: _viewportManager.panZoom,
            style: _resolvedConfig.theme.pinchZoomOverlay,
            canvasSize: canvasSize,
          ),
        ),
      );
    }

    if (frame == null) {
      stackChildren.add(const PlotSamplingIndicator());
    }
    stackChildren.add(_focusRing());

    // B-xvi: build the Stack once with every overlay included,
    // including the pinch-zoom indicator. The previous version
    // wrapped an in-progress list in Stack then mutated it
    // afterwards, which works but couples the Stack construction
    // order to the overlay-add order.
    return stackChildren;
  }
}
