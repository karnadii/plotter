part of 'plot.dart';

extension _PlotStateLifecycleExt on _PlotState {
  /// Builds [_viewportManager] and [_interactionHandler] from the current
  /// widget configuration, wiring gesture callbacks and the selection →
  /// resample bridge. Shared by [initState] and the controller-swap branch
  /// of [didUpdateWidget] so the two paths cannot drift apart.
  void _createManagers() {
    _resetOverlayCaches();
    _viewportManager = ViewportManager(
      initialPanZoom:
          widget.initialPanZoom ??
          widget.controller?.panZoom ??
          const PanZoom(),
      config: _resolvedConfig,
      panZoomNotifier: widget.controller?.panZoomNotifier,
      reducesMotion: () => prefersReducedMotion(context),
      onViewportChanged: () {
        // Home and Reset move the bounds as well.
        _resolvedConfig = _viewportManager.config;
        if (_deferViewportSampleDuringGesture) {
          // No setState while a deferred gesture is in flight.
          // The painter repaints from panZoomSignal (the
          // ListenableBuilder in build subscribes to it), so a
          // widget rebuild here would only resample — exactly what
          // deferral is trying to avoid. The single resample happens
          // in the onScaleEnd handler below.
          return;
        }
        // Pan, pinch, scroll-zoom and animated viewport moves all change
        // the window every frame. Sample progressively (coarse grid, no
        // POI refinement) while it moves; the settle timer restores full
        // quality 120 ms after the last change, exactly as it does for
        // parameter animation.
        _beginInteractiveSampling();
        _needsSample = true;
        if (mounted) _setState(() {});
      },
      // Keys, buttons and double taps all move the view with an animation,
      // so this records every one of them for undo.
      onAnimationEnd: () => _history.record(_viewportManager.position),
    );
    _viewportManager.attach(this);

    _interactionHandler = InteractionHandler(
      _viewportManager,
      widget.controller?.parametersNotifier ??
          ValueNotifier<PlotParameters>(PlotParameters.empty),
      widget.controller?.selectedSeriesNotifier ??
          IdentityValueNotifier<List<PlotSeries>>(const []),
      ownsParameters: widget.controller == null,
      ownsSelectedSeries: widget.controller == null,
    )..tool = widget.tool;

    // Wire the history: every gesture-end that changed the viewport
    // pushes a snapshot; programmatic resets (R / double-tap) push
    // the pre-reset state so undo can revert them; Ctrl/Cmd+Z and
    // Ctrl+Y route through the controller.
    _interactionHandler.onGestureEnd = (changed) {
      if (changed) _history.record(_viewportManager.position);
    };
    _interactionHandler.onBeforeReset = () {
      _history.record(_viewportManager.goal);
    };
    _interactionHandler.onResetViewport = resetViewport;
    _interactionHandler.onUndoRedo = (isRedo) {
      if (isRedo) {
        redo();
      } else {
        undo();
      }
    };
    // `[` / `]` cycle the sampled POIs. Tab stays with focus traversal.
    _interactionHandler.onCyclePoi = _cyclePoi;
    _interactionHandler.onToggleHelp = _toggleHelp;
    _interactionHandler.onDismiss = _dismiss;

    // Selection changes gate per-series POI extraction inside the
    // sampler, so every real selection change must produce a fresh
    // sample request. The dispatch guard compares selection by IDENTITY
    // (see [_lastDispatchedSelection]) — the highlight/pill overlays
    // repaint via their own listeners, but without this bridge the
    // sampled frame (and its POIs) would lag until the next unrelated
    // parameter or viewport change.
    _interactionHandler.selectedSeriesSignal.addListener(_onSelectionChanged);
  }

  /// Marks the plot for resample when the selected series changes.
  void _onSelectionChanged() {
    if (!mounted) return;
    _setState(() => _needsSample = true);
  }

  /// The theme of the plot in the font of the app, or one from the app's theme
  /// where the plot has none.
  PlotTheme _themedStyle() {
    final given = widget.theme;
    final theme = Theme.of(context);
    // This builds the whole theme, and an animation asks for it on every tick,
    // so the last one is used again while nothing changed.
    final cached = _themedStyleCache;
    if (cached != null &&
        _themedFrom == given &&
        identical(_themedScheme, theme.colorScheme) &&
        identical(_themedFont, theme.textTheme.bodyMedium)) {
      return cached;
    }
    _themedFrom = given;
    _themedScheme = theme.colorScheme;
    _themedFont = theme.textTheme.bodyMedium;
    return _themedStyleCache =
        given?.withFontOf(theme) ?? PlotTheme.fromThemeData(theme);
  }
}
