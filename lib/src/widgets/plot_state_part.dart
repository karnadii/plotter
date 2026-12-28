// Interactive plot state: fields, interface surface and lifecycle.
// Sampling, update, rendering and overlay bodies live in sibling part files.
part of 'plot.dart';

class _PlotState extends State<Plot>
    with TickerProviderStateMixin, PlotLifecycle
    implements PlotState {
  late ViewportManager _viewportManager;
  late InteractionHandler _interactionHandler;
  late ResolvedConfig _resolvedConfig;
  PlotRenderContext? _lastRenderContext;
  final _showHelp = ValueNotifier<bool>(false);

  /// Toggles the help overlay. A stable method (not a fresh lambda) so the
  /// memoised control dock never sees a changed callback.
  void _toggleHelp() => _showHelp.value = !_showHelp.value;

  // Memoised chrome overlays (see plot_widget_memo.dart): returning the same
  // widget instance skips their subtree on pan/zoom frames.
  final _dockMemo = _WidgetMemo();
  final _legendMemo = _WidgetMemo();
  final _traceMemo = _WidgetMemo();
  final _pinchMemo = _WidgetMemo();

  // The last theme, and what it was made from (see `_themedStyle`).
  PlotTheme? _themedFrom;
  ColorScheme? _themedScheme;
  TextStyle? _themedFont;
  PlotTheme? _themedStyleCache;

  /// Shared selection-bearing config for the static and overlay paint layers.
  final _selectionConfigs = _SelectionConfigCache();

  // Merged listenables are cached so a rebuild does not unsubscribe from and
  // resubscribe to the underlying notifiers. They depend on the current
  // manager/handler pair, so [_createManagers] clears them.
  Listenable? _traceListenableCache;
  Listenable? _legendListenableCache;
  Listenable? _viewportConfigListenableCache;
  Listenable? _semanticsListenableCache;
  Listenable? _staticLayerListenableCache;
  Listenable? _overlayLayerListenableCache;

  Listenable get _traceListenable =>
      _traceListenableCache ??= Listenable.merge([
        _interactionHandler.mousePositionSignal,
        _interactionHandler.isMouseOverSignal,
        _interactionHandler.snapResultSignal,
      ]);

  Listenable get _legendListenable =>
      _legendListenableCache ??= Listenable.merge([
        _viewportManager.configSignal,
        _interactionHandler.selectedSeriesSignal,
        // The highlight tween updates 12x/sec while it runs; the legend
        // must rebuild each tick so non-selected rows dim immediately.
        seriesHighlightValueSignal,
      ]);

  Listenable get _viewportConfigListenable =>
      _viewportConfigListenableCache ??= Listenable.merge([
        _viewportManager.configSignal,
        _viewportManager.panZoomSignal,
      ]);

  Listenable get _semanticsListenable =>
      _semanticsListenableCache ??= Listenable.merge([
        focusNode,
        _interactionHandler.selectedSeriesSignal,
        _interactionHandler.selectedPoiSignal,
        _interactionHandler.snapResultSignal,
      ]);

  Listenable get _staticLayerListenable =>
      _staticLayerListenableCache ??= Listenable.merge([
        _interactionHandler.isPanningSignal,
        _interactionHandler.selectedSeriesSignal,
        seriesHighlightValueSignal,
      ]);

  Listenable get _overlayLayerListenable =>
      _overlayLayerListenableCache ??= Listenable.merge([
        _interactionHandler.mousePositionSignal,
        _interactionHandler.snapResultSignal,
        _interactionHandler.selectionStartSignal,
        _interactionHandler.selectionCurrentSignal,
        _interactionHandler.isSelectingSignal,
        _interactionHandler.hoveredPoiSignal,
        _interactionHandler.selectedPoisSignal,
        _interactionHandler.isDraggingSnapSignal,
        _interactionHandler.selectedSeriesSignal,
      ]);

  void _resetOverlayCaches() {
    _staticLayerListenableCache = null;
    _overlayLayerListenableCache = null;
    _traceListenableCache = null;
    _legendListenableCache = null;
    _viewportConfigListenableCache = null;
    _semanticsListenableCache = null;
  }

  /// Bridge for sibling part extensions: [setState] is `@protected` and may
  /// only be called from instance members of a [State] subclass. Extensions
  /// on [_PlotState] are not such members, so they route through this.
  void _setState(void Function() fn) => setState(fn);

  final ViewHistory _history = ViewHistory();
  PlotFrame? _frame;
  int _sampleRevision = 0;
  _Signature? _lastSampleSignature;

  /// Signature of the last sample if its view had been this one.
  _Signature Function(ResolvedConfig config)? _signatureOf;

  /// Selection identity at the last dispatched sample. Part of the
  /// dispatch guard because selection changes gate per-series POI
  /// extraction inside the sampler, while [_lastSampleSignature] alone
  /// cannot see them: ResolvedConfig compares selectedSeries
  /// STRUCTURALLY, so moving the selection between structural twins is
  /// invisible to it. Compared with [identical].
  List<PlotSeries>? _lastDispatchedSelection;

  bool _needsSample = false;
  late final LatestSampleDispatcher _sampleDispatcher;
  PlotSamplingPhase _samplingPhase = PlotSamplingPhase.settled;
  Timer? _samplingSettleTimer;

  /// Runs while the wheel turns.
  Timer? _wheelTimer;
  Size? _lastCanvasSize;
  bool _deferViewportSampleDuringGesture = false;

  /// Whether the next frame decides which part of the plane is shown.
  ///
  /// True until the first fit, and again when the series, the bounds or the
  /// sampler change. In between the view stays as it is, whatever the
  /// parameters do, because it belongs to the person who pans and zooms.
  late bool _needsFit = _userViewport.isFitted;

  /// The bounds the widget asks for.
  vp.ViewportSpec get _userViewport =>
      widget.viewport ?? const vp.ViewportSpec();

  /// The widget the open fullscreen route mirrors; null when none is open.
  ValueNotifier<Plot>? _fullscreenSource;

  /// Sampler owned by this state when the widget declared none: curve caches
  /// and previous-frame retention are per plot, not shared across every
  /// default plot on screen.
  SyncExpressionSampler? _ownedSampler;
  PlotSampler get _sampler => WidgetScopedSampler.resolve(
    widget.sampler,
    () => _ownedSampler ??= SyncExpressionSampler(),
  );

  /// The bounds that [resetViewport] goes to: the ones the widget asks for,
  /// with the left out ones fitted. Home does not change them.
  late vp.ViewportSpec _homeBounds;

  /// Whether [_homeBounds] have to be fitted again before they are used,
  /// because the series changed while the view was taken.
  bool _isHomeStale = false;

  /// Whether the person moved the view, or holds something in it right now.
  ///
  /// Other series do not move it then, as it would slip away under their hand.
  bool get _isViewTaken =>
      _interactionHandler.isHeld ||
      _viewportManager.goal != (bounds: _homeBounds, panZoom: const PanZoom());

  /// Whether Reset has somewhere to go.
  bool get _canReset =>
      _isHomeStale ||
      _viewportManager.position !=
          (bounds: _homeBounds, panZoom: const PanZoom());

  @override
  InteractionHandler get interactionHandler => _interactionHandler;

  @override
  ValueListenable<PlotParameters> get parametersSignal =>
      _interactionHandler.parametersSignal;

  @override
  PanZoom get panZoom => _viewportManager.panZoom;

  @override
  vp.ViewportSpec get renderedBounds {
    if (_lastRenderContext != null) {
      return vp.ViewportSpec(
        xMin: _lastRenderContext!.xRange.min,
        xMax: _lastRenderContext!.xRange.max,
        yMin: _lastRenderContext!.yRange.min,
        yMax: _lastRenderContext!.yRange.max,
        lockAspectRatio: false,
      );
    }
    return _resolvedConfig.viewport;
  }

  @override
  List<PlotSeries> get series => widget.spec.series;

  @override
  PlotRenderContext? get view => switch (_lastCanvasSize) {
    final size? => PlotRenderContext(
      _viewportManager.config,
      PanZoom.clamp(_viewportManager.panZoom, _viewportManager.config),
      size,
    ),
    null => null,
  };

  @override
  ValueListenable<PanZoom> get panZoomSignal => _viewportManager.panZoomSignal;

  @override
  void zoomIn() => _viewportManager.zoomIn();

  @override
  void zoomOut() => _viewportManager.zoomOut();

  @override
  void resetViewport() {
    if (_isHomeStale) {
      _homeBounds = _fitted(_userViewport) ?? _homeBounds;
      _isHomeStale = false;
    }
    _moveTo((bounds: _homeBounds, panZoom: const PanZoom()));
  }

  @override
  void animatePanZoom(PanZoom target) => _viewportManager.animateTo(target);

  @override
  SnapResult? get snapResult => _interactionHandler.snapResult;

  @override
  ValueListenable<SnapResult?> get snapResultSignal =>
      _interactionHandler.snapResultSignal;

  @override
  PoiHit? get activePoi => _interactionHandler.selectedPoiSignal.value;

  @override
  ValueListenable<PoiHit?> get selectedPoiSignal =>
      _interactionHandler.selectedPoiSignal;

  @override
  PlotFrame? get frame => _frame;

  @override
  ViewHistory get history => _history;

  @override
  bool get canUndo => _history.canUndo;

  @override
  bool get canRedo => _history.canRedo;

  @override
  PanZoom? undo() {
    _recordPending();
    final next = _history.undo();
    if (next != null) _moveTo(next, isReplay: true);
    return next?.panZoom;
  }

  @override
  PanZoom? redo() {
    _recordPending();
    final next = _history.redo();
    if (next != null) _moveTo(next, isReplay: true);
    return next?.panZoom;
  }

  @override
  void recordPanZoomHistory() => _history.record(_viewportManager.goal);

  @override
  void initState() {
    super.initState();
    assert(debugCheckUniquePlotIds(widget.spec));
    _sampleDispatcher = LatestSampleDispatcher(
      onFrame: _onSampleFrame,
      onError: _onSampleError,
      onContractViolation: _onSampleContractViolation,
    );
    if (widget.sampler is Listenable) {
      (widget.sampler as Listenable).addListener(_onSamplerChanged);
    }
    // `Theme.of(context)` cannot be called from `initState` (it depends
    // on inherited widgets, which aren't wired until `didChangeDependencies`).
    // The themed style is resolved there instead; `initState` uses the
    // static `PlotTheme.light()` default and the first frame swaps it.
    _resolvedConfig = widget._buildConfig();
    // A shared controller notifier would otherwise win over
    // `initialPanZoom`. Seed it, unless another plot currently drives the
    // controller (the fullscreen hand-off, where the live viewport must
    // carry over).
    final controller = widget.controller;
    final initial = widget.initialPanZoom;
    if (controller != null && initial != null && !controller.isAttached) {
      controller.panZoomNotifier.value = initial;
    }
    _homeBounds = _resolvedConfig.viewport;
    // In fullscreen it goes on where the plot on the page is.
    final outer = _FullscreenPlotScope.of(context, widget)?.view;
    if (outer != null) {
      _resolvedConfig = _resolvedConfig.copyWith(viewport: outer.view.bounds);
      _homeBounds = outer.home;
      _isHomeStale = outer.isHomeStale;
      _needsFit = outer.needsFit;
    }
    _createManagers();

    widget.controller?.attach(this);

    // Seed the undo history with the starting viewport so the first
    // user gesture has something to undo back to.
    _history.record(_viewportManager.position);

    initPlotLifecycle();
    WidgetsBinding.instance.addPostFrameCallback((_) => _dispatchSample(null));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The app's theme and the reader's text size arrive here, first after
    // initState and then whenever they change.
    _resolvedConfig = widget
        ._buildConfig(
          resolvedTheme: _themedStyle(),
          textScaler: canvasTextScalerOf(context),
          boldText: MediaQuery.boldTextOf(context),
          localizations: PlotLocalizations.of(context),
        )
        .copyWith(viewport: _resolvedConfig.viewport);
    _viewportManager.updateConfig(_resolvedConfig);
    WidgetsBinding.instance.addPostFrameCallback((_) => _dispatchSample(null));
  }

  @override
  void dispose() {
    if (widget.sampler is Listenable) {
      (widget.sampler as Listenable).removeListener(_onSamplerChanged);
    }
    _interactionHandler.selectedSeriesSignal.removeListener(
      _onSelectionChanged,
    );
    disposePlotLifecycle();
    widget.controller?.detach(this);
    // Handler before manager: the handler's dispose removes its listener
    // from the manager's config signal, which must still be alive.
    _interactionHandler.dispose();
    _viewportManager.dispose();
    _showHelp.dispose();
    _samplingSettleTimer?.cancel();
    _wheelTimer?.cancel();
    _sampleDispatcher.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(Plot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _didUpdateWidgetBody(oldWidget);
  }

  @override
  void toggleFullscreen() {
    _toggleFullscreen();
  }

  /// Apply a mutator function to the viewport for imperative
  /// viewport changes. The [mutator] receives the current
  /// [PanZoom] and returns the new one.
  ///
  /// Programmatic mutations via this verb are explicitly TRANSIENT:
  /// they never record into the undo history (unlike gestures,
  /// keyboard verbs, and zoom buttons, which record on completion).
  /// Call [recordPanZoomHistory] before or after mutating when the
  /// change should be undoable.
  @override
  void mutatePanZoom(
    PanZoom Function(PanZoom current) mutator, {
    bool bypassClamp = false,
  }) {
    _viewportManager.setViewport(
      mutator(_viewportManager.panZoom),
      clamp: !bypassClamp,
    );
  }

  @override
  void setHelpOverlayVisible(bool visible) {
    _showHelp.value = visible;
  }

  /// Fits the viewport to contain the data of all currently configured
  /// series (the Home action). Temporary by design: it rewrites the
  /// live bounds but leaves [_homeBounds] alone, so [resetViewport]
  /// still returns to the default afterwards.
  ///
  /// With a sampler of the host's own the fit goes by the last frame.
  @override
  void fitToData() => _fitToDataBody();

  /// Makes the world rectangle `[xMin, xMax] x [yMin, yMax]` fully visible,
  /// centred; see [PlotController.zoomToRegion].
  @override
  void zoomToRegion({
    required double xMin,
    required double xMax,
    required double yMin,
    required double yMax,
    bool animate = true,
  }) => _zoomToRegionBody(xMin, xMax, yMin, yMax, animate);

  @override
  Widget build(BuildContext context) => _buildBody(context);

  /// Renders the plot to an off-screen `ui.Image`.
  ///
  /// **Lifecycle:** the caller owns the returned image and *must* call
  /// `image.dispose()` when done. Failing to do so leaks the underlying
  /// GPU texture. For one-shot conversions to bytes, prefer
  /// [toPng], which handles disposal internally.
  @override
  Future<ui.Image> toImage({
    Size? size,
    double devicePixelRatio = 1.0,
    PlotImageLegend legend = PlotImageLegend.none,
    PlotTheme? theme,
  }) {
    final renderBox = context.findRenderObject() as RenderBox?;
    final imageSize = size ?? renderBox?.size ?? const Size(400, 300);
    final config = _configInPicture(theme);
    return PlotToImage.toUiImage(
      spec: widget.spec,
      config: config,
      sampler: _sampler,
      parameters: widget.parameters,
      panZoom: PanZoom.clamp(_viewportManager.panZoom, config),
      size: imageSize,
      devicePixelRatio: devicePixelRatio,
      legend: legend,
      textDirection: Directionality.of(context),
    );
  }

  /// Renders the plot to a PNG byte buffer.
  ///
  /// Unlike [toImage], the returned `Uint8List` is a plain Dart object
  /// and does *not* need to be disposed. Use this when the result will
  /// be saved to disk or sent over the wire; use [toImage] only when
  /// you specifically need a `ui.Image` handle (e.g. to composite
  /// into another scene).
  @override
  Future<Uint8List?> toPng({
    Size? size,
    double devicePixelRatio = 1.0,
    PlotImageLegend legend = PlotImageLegend.none,
    PlotTheme? theme,
  }) {
    final renderBox = context.findRenderObject() as RenderBox?;
    final imageSize = size ?? renderBox?.size ?? const Size(400, 300);
    final config = _configInPicture(theme);
    return PlotToImage.toPng(
      spec: widget.spec,
      config: config,
      sampler: _sampler,
      parameters: widget.parameters,
      panZoom: PanZoom.clamp(_viewportManager.panZoom, config),
      size: imageSize,
      devicePixelRatio: devicePixelRatio,
      legend: legend,
      textDirection: Directionality.of(context),
    );
  }

  ResolvedConfig _configInPicture(PlotTheme? theme) => theme == null
      ? _resolvedConfig
      : _resolvedConfig.copyWith(theme: theme.withFontOf(Theme.of(context)));
}
