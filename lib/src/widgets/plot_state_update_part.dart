part of 'plot.dart';

extension _PlotStateUpdateExt on _PlotState {
  bool _onlyInteractiveImageCenterChanged(PlotSpec oldSpec, PlotSpec newSpec) {
    if (oldSpec.title != newSpec.title ||
        oldSpec.series.length != newSpec.series.length) {
      return false;
    }
    var changedCount = 0;
    for (var i = 0; i < oldSpec.series.length; i++) {
      final oldSeries = oldSpec.series[i];
      final newSeries = newSpec.series[i];
      if (oldSeries == newSeries) continue;
      if (oldSeries is! ImageSeries ||
          newSeries is! ImageSeries ||
          !oldSeries.interactive ||
          !newSeries.interactive ||
          oldSeries.copyWith(center: newSeries.center) != newSeries) {
        return false;
      }
      changedCount++;
    }
    return changedCount > 0;
  }

  /// True when every input to [_PlotState._buildConfig] is value-equal to the
  /// previous widget. Annotations are compared by identity (they are an
  /// immutable list by contract), matching how `ResolvedConfig.props` sees
  /// them. The theme must also match the resolved one, which follows the app.
  bool _configInputsUnchanged(Plot old, Plot now, PlotTheme themed) {
    if (old.spec.title != now.spec.title ||
        old.viewport != now.viewport ||
        old.interaction != now.interaction ||
        old.grid != now.grid ||
        old.xAxis != now.xAxis ||
        old.yAxis != now.yAxis ||
        old.rightYAxis != now.rightYAxis ||
        !identical(old.annotations, now.annotations) ||
        old.scale != now.scale ||
        old.theme != now.theme ||
        old.chromeConfig != now.chromeConfig ||
        old.renderers != now.renderers) {
      return false;
    }
    return themed == _resolvedConfig.theme;
  }

  /// Moves home to the new series, and leaves the view where someone took it.
  ///
  /// Returns whether the view showed the series before and shows nothing of
  /// them now, because they are somewhere else.
  bool _isGoneFromView() {
    final shown = view;
    final fitted = _sampler is SyncExpressionSampler
        ? _fitted(_userViewport)
        : null;
    if (fitted == null || shown == null) {
      _isHomeStale = true;
      return false;
    }
    bool isInView(vp.ViewportSpec bounds) =>
        bounds.xMin <= shown.xRange.max &&
        bounds.xMax >= shown.xRange.min &&
        bounds.yMin <= shown.yRange.max &&
        bounds.yMax >= shown.yRange.min;
    final wasInView = isInView(_homeBounds);
    _homeBounds = fitted;
    _isHomeStale = false;
    return !_interactionHandler.isHeld && wasInView && !isInView(fitted);
  }

  /// Takes series that the app has deleted out of the selection. Otherwise all
  /// the others would stay dimmed for something that isn't there.
  void _deselectDeleted() {
    bool isThere(PlotSeries one) => widget.spec.series.any(one.sameSeriesAs);
    if (_interactionHandler.selectedSeries.every(isThere)) return;
    // The app may build something from the selection, and can't during a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final left = _interactionHandler.selectedSeries.where(isThere).toList();
      _interactionHandler.selectSeries(
        left,
        position: left.isEmpty
            ? null
            : _interactionHandler.selectedSeriesPositionSignal.value,
      );
    });
  }

  void _didUpdateWidgetBody(Plot oldWidget) {
    assert(
      widget.spec == oldWidget.spec || debugCheckUniquePlotIds(widget.spec),
    );
    _syncFullscreenSource();
    if (widget.controller != oldWidget.controller) {
      // The managers hold references to the old controller's shared
      // notifiers (viewport, parameters, selection). Rebuilding them is
      // required — otherwise drags/selects keep writing to the detached
      // controller. Live state is carried over via the new controller's
      // notifiers (seeded before the managers adopt them, so no setState
      // fires mid-didUpdateWidget); the undo history holds plain values
      // and survives the swap untouched.
      oldWidget.controller?.detach(this);
      final currentViewport = _viewportManager.panZoom;
      final goal = _viewportManager.goal;
      final currentParams = _interactionHandler.parametersSignal.value;
      final currentSelection = _interactionHandler.selectedSeries;
      _interactionHandler.selectedSeriesSignal.removeListener(
        _onSelectionChanged,
      );
      _interactionHandler.dispose();
      _viewportManager.dispose();
      final next = widget.controller;
      if (next != null) {
        next.panZoomNotifier.value = currentViewport;
        next.parametersNotifier.value = currentParams;
        next.selectedSeriesNotifier.value = currentSelection;
      }
      _createManagers();
      // Attach only once the new interaction handler exists: the controller
      // mirrors that handler's signals the moment it attaches, and the old
      // handler was disposed above.
      widget.controller?.attach(this);
      // Re-bind the highlight tween to the new handler (see
      // reinitPlotLifecycle — the old subscription must come off the
      // old handler explicitly).
      reinitPlotLifecycle();
      _moveTo(goal);
    }

    _interactionHandler.tool = widget.tool;

    if (!identical(widget.sampler, oldWidget.sampler)) {
      _sampleDispatcher.invalidate();
      _lastSampleSignature = null;
      if (oldWidget.sampler is Listenable) {
        (oldWidget.sampler as Listenable).removeListener(_onSamplerChanged);
      }
      if (widget.sampler is Listenable) {
        (widget.sampler as Listenable).addListener(_onSamplerChanged);
      }
    }

    final themed = _themedStyle();
    // A parameter-only tick rebuilds the Plot widget but none of its config
    // inputs. Reuse the resolved instance so every downstream `identical`
    // short-circuit (config == config, sample signature, painter identity)
    // actually fires instead of paying a fresh 12-field Equatable walk.
    final newConfig = _configInputsUnchanged(oldWidget, widget, themed)
        ? _resolvedConfig
        : widget._buildConfig(
            resolvedTheme: themed,
            textScaler: canvasTextScalerOf(context),
            boldText: MediaQuery.boldTextOf(context),
            localizations: PlotLocalizations.of(context),
          );
    final oldBounds = oldWidget.viewport ?? const vp.ViewportSpec();
    final newBounds = widget.viewport ?? const vp.ViewportSpec();
    final boundsChanged = oldBounds != newBounds;
    final specChanged = widget.spec != oldWidget.spec;
    final imageDragOnly =
        specChanged &&
        _onlyInteractiveImageCenterChanged(oldWidget.spec, widget.spec);
    final samplerChanged = !identical(widget.sampler, oldWidget.sampler);
    final parametersChanged = widget.parameters != oldWidget.parameters;
    if (specChanged) _deselectDeleted();
    if (parametersChanged) _beginInteractiveSampling();
    final styleChanged = newConfig.theme != _resolvedConfig.theme;
    final scaleChanged = widget.scale != oldWidget.scale;
    // A pan is a number of decades on a log axis, so a view of the one axis
    // means nothing on the other.
    final axesChanged =
        newConfig.scale.xScale != _resolvedConfig.scale.xScale ||
        newConfig.scale.yScale != _resolvedConfig.scale.yScale;
    final isNewView = boundsChanged || axesChanged;
    final isTaken = _isViewTaken;
    // Capture this before assigning [_resolvedConfig]. The final sampling
    // decision below must still see configuration-only changes such as scale
    // and right-axis updates.
    final configChanged = newConfig != _resolvedConfig;

    // A fitted view stays until the next fit, and so does a trip of Home as
    // long as nobody asks for other bounds.
    final settled = settledViewport(widget.viewport, widget.spec.series);
    final isAway = _homeBounds != _resolvedConfig.viewport;
    final view = newBounds.isFitted || (isAway && !isNewView)
        ? _resolvedConfig.viewport
        : settled;
    final config = newConfig.viewport == view
        ? newConfig
        : newConfig.copyWith(viewport: view);
    if (!identical(config, _resolvedConfig)) {
      _resolvedConfig = config;
      _viewportManager.updateConfig(config);
    }
    if (!newBounds.isFitted) {
      _homeBounds = settled;
      _isHomeStale = false;
      _needsFit = false;
    } else if (isNewView) {
      _needsFit = true;
    } else if ((specChanged && !imageDragOnly) ||
        samplerChanged ||
        scaleChanged) {
      _needsFit = _needsFit || !isTaken || _isGoneFromView();
    }
    if (isNewView || (_needsFit && isTaken)) {
      _viewportManager.setViewport(const PanZoom(), clamp: false);
    }

    if (widget.initialPanZoom != oldWidget.initialPanZoom &&
        widget.initialPanZoom != null) {
      _viewportManager.setViewport(widget.initialPanZoom!, clamp: false);
    }

    if (isNewView) {
      _history
        ..clear()
        ..record(_viewportManager.goal);
    }

    if (configChanged ||
        specChanged ||
        samplerChanged ||
        parametersChanged ||
        styleChanged ||
        boundsChanged ||
        scaleChanged ||
        widget.initialPanZoom != oldWidget.initialPanZoom) {
      _needsSample = true;
    }
  }
}
