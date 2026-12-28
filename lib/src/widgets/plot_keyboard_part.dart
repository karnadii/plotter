// The keyboard focus of the plot and what a screen reader gets from it.
part of 'plot.dart';

extension _PlotKeyboardExt on _PlotState {
  /// Closes the topmost thing: the help, then the selection, then the
  /// fullscreen page. Returns false when there is nothing to close, so that
  /// `Esc` goes on to the app.
  bool _dismiss() {
    if (_showHelp.value) {
      _showHelp.value = false;
      return true;
    }
    if (_interactionHandler.selectedSeries.isNotEmpty ||
        _interactionHandler.activePoi != null) {
      _interactionHandler
        ..selectSeries(const [])
        ..clearPoiSelection();
      return true;
    }
    if (_FullscreenPlotScope.of(context, widget) == null) return false;
    _toggleFullscreen();
    return true;
  }

  KeyEventResult _onKeyEvent(KeyEvent event, Size canvasSize) {
    // The view behind the help stays where it is.
    if (_showHelp.value &&
        event.logicalKey != LogicalKeyboardKey.escape &&
        event.character != '?') {
      return KeyEventResult.ignored;
    }
    return _interactionHandler.onKeyEvent(event, canvasSize);
  }

  /// The points of interest in [_frame], curve by curve, without those that the
  /// plot or a series never shows.
  Iterable<PoiHit> get _poiHits sync* {
    if (_resolvedConfig.interaction.poiVisibility == PoiVisibility.none) return;
    for (final sampled in _frame?.series ?? const <SampledSeries>[]) {
      final source = sampled.source;
      if (!source.visible || source.style?.showPois == false) continue;
      // Built-in curves keep their points on the curve. A sample of the host's
      // own has them itself.
      final points = sampled is SampledCurveSeries
          ? sampled.curve.pois
          : sampled.pointsOfInterest;
      for (final point in points) {
        if (point.poiKind != null) {
          yield PoiHit(point: point, series: source);
        }
      }
    }
  }

  /// Selects the next (or previous) point of interest.
  void _cyclePoi(bool next) {
    final hits = _poiHits.toList();
    if (hits.isEmpty) return;
    final index = switch (_interactionHandler.activePoi) {
      null => -1,
      final current => hits.indexOf(current),
    };
    _interactionHandler.selectPoi(
      index < 0 ? hits.first : hits[(index + (next ? 1 : -1)) % hits.length],
    );
  }

  /// Around the whole plot while the keyboard is on it.
  Widget _focusRing() => Positioned.fill(
    child: ValueListenableBuilder(
      valueListenable: isReachedByKey,
      builder: (context, isReached, _) => isReached
          ? FocusRing(color: _resolvedConfig.theme.focusColor)
          : const SizedBox.shrink(),
    ),
  );

  /// The painted plot as one thing for a screen reader: its name, what it
  /// shows, and what can be done with it.
  Widget _speaking(PlotRenderContext ctx, PlotFrame? frame, Widget child) =>
      ListenableBuilder(
        listenable: _semanticsListenable,
        builder: (context, child) {
          final speech = PlotSpeech(context, ctx);
          final takesKeys = ctx.config.interaction.enableKeyboard;
          return Semantics(
            container: true,
            label: speech.label,
            value: speech.value(
              frame: frame,
              selected: _interactionHandler.selectedSeriesSignal.value,
              // The mouse moves on while a point stays selected.
              snap: _interactionHandler.activePoi == null
                  ? _interactionHandler.snapResultSignal.value
                  : null,
            ),
            focusable: takesKeys,
            focused: takesKeys ? focusNode.hasPrimaryFocus : null,
            onFocus: takesKeys && defaultTargetPlatform != TargetPlatform.iOS
                ? focusNode.requestFocus
                : null,
            customSemanticsActions: _semanticsActions(ctx, speech.loc),
            excludeSemantics: true,
            child: child,
          );
        },
        child: child,
      );

  Map<CustomSemanticsAction, VoidCallback> _semanticsActions(
    PlotRenderContext ctx,
    PlotLocalizations loc,
  ) {
    final config = ctx.config;
    final hasPois = _poiHits.isNotEmpty;
    return {
      if (hasPois) ...{
        CustomSemanticsAction(label: loc.nextPoiAction): () => _cyclePoi(true),
        CustomSemanticsAction(label: loc.previousPoiAction): () =>
            _cyclePoi(false),
      },
      if (config.interaction.enablePan)
        ...stepActions(loc, (step) {
          _interactionHandler.moveView(step.x, step.y, ctx.size);
          _announceView(ctx);
        }),
      if (config.interaction.enableZoom) ...{
        if (canZoomIn(config, ctx.panZoom))
          CustomSemanticsAction(label: loc.dockZoomIn): () {
            _viewportManager.zoomIn();
            _announceView(ctx);
          },
        if (canZoomOut(config, ctx.panZoom))
          CustomSemanticsAction(label: loc.dockZoomOut): () {
            _viewportManager.zoomOut();
            _announceView(ctx);
          },
      },
    };
  }

  /// Says what the plot shows once the move that began is over.
  void _announceView(PlotRenderContext ctx) {
    final (:bounds, :panZoom) = _viewportManager.goal;
    final config = ctx.config.copyWith(viewport: bounds);
    announce(
      context,
      PlotSpeech(
        context,
        PlotRenderContext(config, PanZoom.clamp(panZoom, config), ctx.size),
      ).view,
    );
  }

  /// A place at the selected point of interest that a screen reader reads out
  /// as soon as another one is selected.
  Widget _spokenPoi(PlotRenderContext ctx) => ListenableBuilder(
    listenable: _interactionHandler.selectedPoiSignal,
    builder: (context, _) {
      final hit = _interactionHandler.selectedPoiSignal.value;
      if (hit == null) return const SizedBox.shrink();
      final text = PlotSpeech(context, ctx).poi(hit, widget.spec.series);
      final at = Offset(
        ctx.mapX(hit.point.x),
        ctx.mapYForAxis(hit.point.y, hit.series.yAxis),
      );
      if (text == null || !at.isFinite) return const SizedBox.shrink();
      return Positioned.fromRect(
        rect: Rect.fromCenter(center: at, width: 48, height: 48),
        child: Semantics(
          container: true,
          liveRegion: true,
          label: text,
          child: const SizedBox.expand(),
        ),
      );
    },
  );

  /// The draggable points for the arrow keys and a screen reader.
  Widget _pointHandles(PlotRenderContext ctx, PlotFrame? frame) {
    final values = widget.parameters.values;
    return FocusTraversalGroup(
      child: Stack(
        children: [
          for (final point in widget.draggablePoints)
            if ((values[point.xParam], values[point.yParam]) case (
              final x?,
              final y?,
            ))
              if (ctx.worldToCanvas(Offset(x, y)) case final at
                  when at.isFinite && ctx.dataRect.inflate(1).contains(at))
                MovableHandle(
                  key: ValueKey((point.xParam, point.yParam)),
                  center: at,
                  size: Size.fromRadius(point.radius),
                  label: switch (point.label) {
                    null || '' => point.xParam,
                    final label => label,
                  },
                  value: ctx.formatPoint(x, y),
                  focusColor: ctx.config.theme.focusColor,
                  sideways: point.dragMode != DragMode.vertical,
                  upAndDown: point.dragMode != DragMode.horizontal,
                  onStep: (step, {required isFine}) {
                    final to = _interactionHandler.stepPoint(
                      point,
                      ctx.size,
                      sideways: step.x,
                      up: step.y,
                      isFine: isFine,
                      parameters: widget.parameters,
                      frame: frame,
                    );
                    return to == null ? null : ctx.formatPoint(to.dx, to.dy);
                  },
                ),
        ],
      ),
    );
  }
}
