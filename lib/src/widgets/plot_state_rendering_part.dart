part of 'plot.dart';

extension _PlotStateRenderingExt on _PlotState {
  void _toggleFullscreen() {
    if (!mounted) return;
    // Only pop a route this plot actually pushed. A programmatic
    // toggleFullscreen() on a non-fullscreen plot with a hidden button
    // must not pop whatever route happens to be on top.
    if (_FullscreenPlotScope.of(context, widget) != null) {
      Navigator.of(context).pop(_viewState);
      return;
    }
    if (!_resolvedConfig.effectiveShowFullscreenButton) return;

    final source = ValueNotifier<Plot>(widget);
    _fullscreenSource = source;
    final navigator = Navigator.of(context);
    // The theme, the language and the direction around the plot come along.
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final words = _resolvedConfig.localizations;
    final textDirection = Directionality.of(context);
    navigator
        .push<_ViewState>(
          PageRouteBuilder(
            pageBuilder: (_, animation, _) => themes.wrap(
              _FullscreenPlotPage(
                source: source,
                resolveSampler: () => _sampler,
                view: _viewState,
                localizations: words,
                textDirection: textDirection,
              ),
            ),
            transitionsBuilder: (_, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
            transitionDuration: const Duration(milliseconds: 300),
          ),
        )
        .then((updated) {
          if (identical(_fullscreenSource, source)) _fullscreenSource = null;
          source.dispose();
          if (updated != null && mounted) {
            _homeBounds = updated.home;
            _isHomeStale = updated.isHomeStale;
            _moveTo(updated.view);
          }
          // The inner plot's dispose detached the controller; re-attach it
          // so later calls (e.g. `controller.zoomIn()`) drive this plot.
          if (mounted) widget.controller?.attach(this);
        });
  }

  _ViewState get _viewState => (
    view: _viewportManager.goal,
    home: _homeBounds,
    isHomeStale: _isHomeStale,
    needsFit: _needsFit,
  );

  /// Hands the current widget to an open fullscreen route. Deferred to after
  /// the frame: the route is not a descendant of this plot, so notifying it
  /// from `didUpdateWidget` (mid-build) would be an illegal markNeedsBuild.
  void _syncFullscreenSource() {
    final source = _fullscreenSource;
    if (source == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (identical(_fullscreenSource, source)) source.value = widget;
    });
  }

  bool get _isMinimalMode =>
      !_resolvedConfig.interaction.enableCrosshair &&
      !_resolvedConfig.interaction.enableSnapToCurve &&
      !_resolvedConfig.effectiveShowZoomControls &&
      !_resolvedConfig.effectiveShowFullscreenButton &&
      !_resolvedConfig.effectiveShowHelpButton;

  /// Zooms with the wheel, or with two fingers on the trackpad of a browser.
  ///
  /// The page around the plot scrolls instead when the zoom has reached its
  /// limit or is switched off.
  void _onPointerSignal(PointerSignalEvent event, Size canvasSize) {
    final factor = switch (event) {
      PointerScrollEvent(:final scrollDelta) => wheelZoomFactor(scrollDelta.dy),
      PointerScaleEvent(:final scale) => scale,
      _ => 1.0,
    };
    if (factor == 1 || !_viewportManager.canZoomAt(factor)) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _viewportManager.zoomAt(event.localPosition, canvasSize, factor);
      _wheelTimer?.cancel();
      _wheelTimer = Timer(const Duration(milliseconds: 300), _recordWheel);
    });
  }

  /// Ends the turn of the wheel, which is one step for undo.
  void _recordWheel() {
    if (_wheelTimer == null) return;
    _wheelTimer?.cancel();
    _wheelTimer = null;
    _history.record(_viewportManager.position);
  }

  Widget _buildBody(BuildContext context) {
    final pad = _resolvedConfig.padding;
    final minimal = _isMinimalMode;

    return PlotBox(
      builder: (context, canvasSize) {
        final sizeChanged = canvasSize != _lastCanvasSize;
        _lastCanvasSize = canvasSize;
        if (_needsSample || sizeChanged) {
          // Dispatch inline so a sync sampler can land its
          // result in the same build — no stale-data frame on pan/zoom.
          // _dispatchSample handles the async case by scheduling a
          // post-frame callback when it sees a non-sync future.
          _dispatchSample(canvasSize, inBuild: true);
        }
        final frame = _frame;

        final stackChildren = buildOverlayStack(
          canvasSize: canvasSize,
          pad: pad,
          minimal: minimal,
          frame: frame,
        );
        Widget plotChild = PlotOverlayBase(
          theme: _resolvedConfig.theme,
          child: Stack(children: stackChildren),
        );

        final enableGestures =
            _resolvedConfig.interaction.enablePan ||
            _resolvedConfig.interaction.enableZoom ||
            _resolvedConfig.interaction.enableZoomToRect ||
            widget.tool != null;

        if (_resolvedConfig.interaction.enableKeyboard &&
            !_resolvedConfig.interaction.autofocus) {
          plotChild = Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => requestKeyboardFocus(),
            child: plotChild,
          );
        }
        plotChild = Listener(
          behavior: HitTestBehavior.translucent,
          // Gated like the scale callbacks below: a plot with gestures
          // disabled must not start snap-drags either.
          onPointerDown: enableGestures
              ? (e) {
                  _interactionHandler.onPointerDown(
                    e,
                    canvasSize,
                    frame,
                    draggablePoints: widget.draggablePoints,
                    parameters: widget.parameters,
                  );
                }
              : null,
          onPointerUp: enableGestures ? _interactionHandler.onPointerUp : null,
          onPointerCancel: enableGestures
              ? _interactionHandler.onPointerCancel
              : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // A screen reader taps without a place, which would select whatever
            // is in the corner.
            excludeFromSemantics: true,
            onScaleStart: enableGestures
                ? (d) {
                    requestKeyboardFocus();
                    _deferViewportSampleDuringGesture =
                        _resolvedConfig.interaction.deferSeriesUpdateDuringPan;
                    _interactionHandler.onScaleStart(
                      d,
                      canvasSize,
                      draggablePoints: widget.draggablePoints,
                      parameters: widget.parameters,
                      frame: frame,
                    );
                  }
                : null,
            onScaleUpdate: enableGestures
                ? (d) => _interactionHandler.onScaleUpdate(
                    d,
                    canvasSize,
                    frame,
                    draggablePoints: widget.draggablePoints,
                    parameters: widget.parameters,
                  )
                : null,
            onScaleEnd: enableGestures
                ? (_) {
                    final shouldResample = _interactionHandler.onScaleEnd();
                    _deferViewportSampleDuringGesture = false;
                    if (shouldResample) {
                      _needsSample = true;
                      if (mounted) _setState(() {});
                    }
                  }
                : null,
            // Double taps are found in here as well: a recognizer for them
            // would hold back every tap on the plot and its buttons by 300 ms.
            onTapUp: (d) => _interactionHandler.onTap(
              d,
              canvasSize,
              frame,
              selects: !minimal,
            ),
            child: plotChild,
          ),
        );

        if (_resolvedConfig.interaction.enableKeyboard) {
          plotChild = Focus(
            focusNode: focusNode,
            // The painted plot says it, see [_speaking].
            includeSemantics: false,
            autofocus: _resolvedConfig.interaction.autofocus,
            onKeyEvent: (_, event) => _onKeyEvent(event, canvasSize),
            child: plotChild,
          );
        }

        plotChild = Listener(
          onPointerSignal: (event) => _onPointerSignal(event, canvasSize),
          child: plotChild,
        );

        return _CursorRegion(
          cursorSignal: _interactionHandler.cursorSignal,
          onHover: minimal
              ? null
              : (e) => _interactionHandler.onHover(
                  e,
                  canvasSize,
                  frame,
                  draggablePoints: widget.draggablePoints,
                  parameters: widget.parameters,
                ),
          onExit: minimal ? null : _interactionHandler.onExit,
          child: plotChild,
        );
      },
    );
  }
}
