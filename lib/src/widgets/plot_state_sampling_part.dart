part of 'plot.dart';

/// What a sample depends on. Two equal ones give the same frame.
typedef _Signature = (
  PlotSpec,
  ResolvedConfig,
  PanZoom,
  Size,
  PlotParameters,
  int,
  PlotSamplingPhase,
);

extension _PlotStateSamplingExt on _PlotState {
  void _onSamplerChanged() {
    if (!mounted) return;
    _sampleDispatcher.invalidate();
    _lastSampleSignature = null;
    _setState(() => _needsSample = true);
  }

  void _beginInteractiveSampling() {
    _samplingPhase = PlotSamplingPhase.interactive;
    _samplingSettleTimer?.cancel();
    _samplingSettleTimer = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      _setState(() {
        _samplingPhase = PlotSamplingPhase.settled;
        _lastSampleSignature = null;
        _needsSample = true;
      });
    });
  }

  /// Dispatches a sample. For [SyncExpressionSampler] the result is
  /// available immediately; we apply it directly (no setState) so the
  /// caller can use the new [_frame] in the same build. For truly
  /// async samplers, the latest-only dispatcher updates [_frame] via
  /// setState when the future resolves.
  ///
  /// Twin: `StaticPlot._dispatchSample` in `static_plot.dart` is the
  /// same signature/in-build protocol, deliberately NOT extracted —
  /// the interactive lifecycle here (gesture-phase sampling,
  /// selection-aware signatures, autofit refits) differs from the
  /// static one-shot path. Keep the two in sync when changing the
  /// shared protocol (signature shape, `dispatchedInBuild` use).
  ///
  /// [inBuild] tells the dispatcher whether to use setState (callback
  /// context, default) or direct mutation (mid-build, where setState
  /// is forbidden and unnecessary since the current build will pick
  /// up the new [_frame]).
  void _dispatchSample(Size? size, {bool inBuild = false}) {
    if (!mounted) return;
    _needsSample = false;
    final renderBox = context.findRenderObject() as RenderBox?;
    final sampleSize = size ?? renderBox?.size ?? const Size(400, 300);
    if (sampleSize.width <= 0 || sampleSize.height <= 0) return;

    final config = _needsFit
        ? _resolvedConfig.copyWith(viewport: _userViewport)
        : _resolvedConfig;
    // Clamp the viewport for sampling so the sampled bounds match
    // the clamped PlotRenderContext the painter builds. Without
    // this, an over-clamp pan produces a frame whose bounds are
    // outside the visible area — the renderer can't draw those
    // cells inside dataRect and they vanish, exposing the
    // cartesian grid behind.
    final samplingViewport = PanZoom.clamp(_viewportManager.panZoom, config);
    _Signature signatureOf(ResolvedConfig config) => (
      widget.spec,
      config,
      samplingViewport,
      sampleSize,
      widget.parameters,
      _sampleDispatcher.generation,
      _samplingPhase,
    );
    final signature = signatureOf(config);
    final selection = _interactionHandler.selectedSeriesSignal.value;
    if (_lastSampleSignature == signature &&
        identical(selection, _lastDispatchedSelection)) {
      return;
    }
    _lastSampleSignature = signature;
    _signatureOf = signatureOf;
    _lastDispatchedSelection = selection;

    final revision = ++_sampleRevision;
    final request = PlotSampleRequest(
      spec: widget.spec,
      // The sampler must see the CURRENT selection: selected-series POI
      // visibility is gated on it (PlotPainterUtils.isPoiVisible), so
      // interactive frames can keep POIs for a retained selection only if
      // the dispatched config carries it.
      config: config.copyWith(selectedSeries: selection),
      panZoom: samplingViewport,
      size: sampleSize,
      parameters: widget.parameters,
      revision: revision,
      phase: _samplingPhase,
    );

    _sampleDispatcher.submit(
      sampler: _sampler,
      request: request,
      dispatchedInBuild: inBuild,
    );
  }

  void _applyFrame(PlotFrame frame, int revision, {required bool useSetState}) {
    // A sampler must return the frame for the request that produced it. A
    // mismatched frame is stale even when the widget-local request is current
    // (for example, after a shared sampler/cache race).
    if (frame.revision != revision) {
      assert(() {
        debugPrint(
          'Plot ignored stale frame: expected revision $revision, '
          'received ${frame.revision}',
        );
        return true;
      }());
      return;
    }

    void apply() {
      _frame = frame;
      _publishFrame();
      if (!_needsFit) return;
      // A sampler of the host's own does not have to fit anything.
      final fitted = frame.fittedViewport ?? _userViewport;
      _resolvedConfig = _resolvedConfig.copyWith(viewport: fitted);
      _viewportManager.updateConfig(_resolvedConfig);
      // The fitted view is where Reset returns to.
      _homeBounds = fitted;
      _isHomeStale = false;
      _needsFit = false;
      // What undo knows were places in the view before.
      _history
        ..clear()
        ..record(_viewportManager.goal);
      // The frame was sampled for this view already.
      if (_lastSampleSignature != null) {
        _lastSampleSignature = _signatureOf?.call(_resolvedConfig);
      }
    }

    if (useSetState) {
      _setState(apply);
    } else {
      apply();
    }
  }

  void _onSampleFrame(
    PlotFrame frame, {
    required bool synchronous,
    required bool dispatchedInBuild,
  }) {
    if (!mounted) return;
    _applyFrame(
      frame,
      frame.revision,
      useSetState: !(synchronous && dispatchedInBuild),
    );
  }

  void _onSampleContractViolation(PlotSampleRequest request, PlotFrame frame) {
    assert(() {
      debugPrint(
        'Plot ignored stale frame: expected revision ${request.revision}, '
        'received ${frame.revision}',
      );
      return true;
    }());
  }

  void _onSampleError(
    Object error,
    StackTrace stackTrace, {
    required bool dispatchedInBuild,
  }) {
    if (!mounted) return;
    void apply() {
      _frame = PlotFrame(
        series: const [],
        revision: _sampleRevision,
        status: PlotSampleStatus.error,
        diagnostic: PlotFrameDiagnostic(
          cause: PlotFrameFailureCause.samplerThrew,
          message: error.toString(),
          error: error,
          stackTrace: stackTrace,
        ),
      );
      _publishFrame();
    }

    if (dispatchedInBuild) {
      apply();
    } else {
      _setState(apply);
    }
  }

  /// Mirrors the latest frame (and its diagnostic) onto the controller's
  /// `signals.frame` and `signals.diagnostic`. A synchronous sampler can land a
  /// frame in the middle of a build, where notifying listeners is illegal, so
  /// that case is deferred to after the frame and publishes whatever the
  /// then-current frame says.
  void _publishFrame() {
    final controller = widget.controller;
    if (controller == null) return;
    void publish() {
      final latest = _frame;
      controller.frameNotifier.value = latest;
      final diagnostic = latest?.diagnostic;
      if (controller.diagnosticNotifier.value != diagnostic) {
        controller.diagnosticNotifier.value = diagnostic;
      }
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || controller.isDisposed) return;
        publish();
      });
      return;
    }
    publish();
  }
}
