part of 'plot_controller.dart';

/// Stable handle that survives widget rebuilds and lets you
/// talk to a [Plot] from outside its widget tree.
///
/// Implements [ChangeNotifier] so it follows the same
/// `Listenable` idiom as Flutter's `ScrollController`,
/// `TabController`, and `TextEditingController`: the controller
/// is the observable, the [Plot] is the producer, and external
/// widgets / tests can subscribe via [addListener] to react to
/// attach / detach / replace events. Pass a single instance to
/// `Plot(controller: ...)` and the plot will attach itself when
/// it mounts.
///
/// A controller may be re-attached (e.g. during hot-reload);
/// the previous state is auto-detached so the new one can take
/// over.
class PlotController extends ChangeNotifier {
  /// Creates a controller, optionally seeded with [initialPanZoom] before
  /// the plot mounts.
  PlotController({PanZoom initialPanZoom = const PanZoom()})
    : _viewportNotifier = createViewportNotifier(initialPanZoom);

  PlotState? _plotState;

  // The controller owns these, so that a listener added before the plot mounts
  // keeps working. The plot writes to them once it is there.

  final ValueNotifier<PlotParameters> _parameters =
      ValueNotifier<PlotParameters>(PlotParameters.empty);

  final ValueNotifier<PanZoom> _viewportNotifier;

  /// Identity-comparing ([IdentityValueNotifier]): series types are
  /// Equatable, so a plain ValueNotifier would swallow the write when
  /// the selection moves between structurally equal series instances.
  final ValueNotifier<List<PlotSeries>> _selectedSeriesNotifier =
      IdentityValueNotifier<List<PlotSeries>>(const []);

  /// Shared with the interaction handler of the plot.
  @internal
  ValueNotifier<PlotParameters> get parametersNotifier => _parameters;

  /// Shared with the viewport manager of the plot.
  @internal
  ValueNotifier<PanZoom> get panZoomNotifier => _viewportNotifier;

  /// Shared with the interaction handler of the plot.
  @internal
  ValueNotifier<List<PlotSeries>> get selectedSeriesNotifier =>
      _selectedSeriesNotifier;

  final ValueNotifier<PlotFrameDiagnostic?> _diagnostic =
      ValueNotifier<PlotFrameDiagnostic?>(null);

  /// Identity-compared: every sampled frame is a new object, and a deep
  /// `==` over the sampled series would cost more than the notification.
  final ValueNotifier<PlotFrame?> _frame = IdentityValueNotifier<PlotFrame?>(
    null,
  );

  /// Why the latest sampled frame is incomplete, or `null` when it is fine.
  ///
  /// This is how a host learns that a series could not be drawn: an
  /// unparseable expression ([PlotFrameFailureCause.expressionInvalid]), a
  /// series with no renderer, a degenerate range, or a sampler that threw
  /// ([PlotFrameFailureCause.samplerThrew], with the original exception on
  /// [PlotFrameDiagnostic.error]). Owned by the controller, so it is valid from
  /// construction (before the plot attaches) and keeps its value across attach,
  /// detach and fullscreen. Observe it with `signals.diagnostic`.
  PlotFrameDiagnostic? get diagnostic => _diagnostic.value;

  /// The latest frame the plot sampled, or `null` before the first one.
  /// Observe it with `signals.frame`.
  PlotFrame? get frame => _frame.value;

  /// Written by the attached plot as frames land.
  @internal
  ValueNotifier<PlotFrameDiagnostic?> get diagnosticNotifier => _diagnostic;

  /// Written by the attached plot as frames land.
  @internal
  ValueNotifier<PlotFrame?> get frameNotifier => _frame;

  /// Attaches this controller to [state]. Called automatically by
  /// the [Plot] widget on mount. If already attached to a different
  /// state, the previous state is auto-detached.
  ///
  /// Listeners subscribed via [addListener] are notified when the
  /// bound state actually changes (initial attach, replace during
  /// hot-reload). A no-op attach — same state passed twice — does
  /// not notify.
  @internal
  void attach(PlotState state) {
    if (identical(_plotState, state)) return;
    // The pointer, snap and POI signals come from the handler of the plot, which
    // changes with it after fullscreen and a hot reload; `signals` itself never
    // changes.
    _unmirror();
    _plotState = state;
    _mirror(state.interactionHandler);
    notifyListeners();
  }

  /// Detaches this controller from [state]. Called automatically by
  /// the [Plot] widget on dispose. Listeners are notified only when
  /// the bound state actually changes from [state] to `null`.
  @internal
  void detach(PlotState state) {
    if (_plotState == state) {
      _plotState = null;
      _unmirror();
      notifyListeners();
    }
  }

  /// Whether this controller is currently attached to a [Plot].
  bool get isAttached => _plotState != null;

  /// The current [PlotState] handle, or `null` if the controller is
  /// not attached to a [Plot] yet (e.g. before the first frame).
  /// The returned object exposes the live [ViewportManager] and
  /// the reactive interaction state (snap result, selected series,
  /// mouse position, etc.).
  @internal
  PlotState? get plotState => _plotState;

  /// Every observable the plot publishes, as [ValueListenable]s.
  ///
  /// Valid from construction: the instance never changes, listeners added
  /// before a plot attaches keep working, and they survive detach, re-attach,
  /// fullscreen and hot reload. While no plot is attached each signal sits at
  /// its resting value (`null`, empty, the basic cursor, or the last
  /// viewport / parameters / selection the controller holds).
  PlotSignals get signals => _signals;

  // Controller-owned notifiers behind [signals]. viewport, parameters and
  // selectedSeries are the very notifiers the plot shares; the rest are
  // mirrored from the attached plot's interaction handler (see [_mirror]) and
  // sit at their resting value while no plot is attached.
  final ValueNotifier<SnapResult?> _cursorSnap = ValueNotifier(null);
  final ValueNotifier<PoiHit?> _activePoi = ValueNotifier(null);
  final ValueNotifier<PoiHit?> _hoveredPoi = ValueNotifier(null);
  final ValueNotifier<List<PoiHit>> _pinnedPois = ValueNotifier(const []);
  final ValueNotifier<Offset?> _selectedSeriesPosition = ValueNotifier(null);
  final ValueNotifier<MouseCursor> _cursor = ValueNotifier(
    SystemMouseCursors.basic,
  );
  final ValueNotifier<Offset?> _pointer = ValueNotifier(null);

  late final PlotSignals _signals = PlotSignals(
    panZoom: _viewportNotifier,
    parameters: _parameters,
    selectedSeries: _selectedSeriesNotifier,
    cursorSnap: _cursorSnap,
    activePoi: _activePoi,
    hoveredPoi: _hoveredPoi,
    pinnedPois: _pinnedPois,
    selectedSeriesPosition: _selectedSeriesPosition,
    cursor: _cursor,
    pointer: _pointer,
    frame: _frame,
    diagnostic: _diagnostic,
  );

  /// Undo callbacks for the currently installed mirrors.
  final List<VoidCallback> _mirrorUndo = [];

  /// The attached plot; throws a [StateError] when there is none.
  PlotState get _attached =>
      _plotState ??
      (throw StateError(
        'This PlotController has no plot. Pass it to a Plot widget first.',
      ));

  /// The current pan/zoom. The controller owns this value (the attached plot
  /// shares the same notifier), so it can be read before the plot attaches.
  PanZoom get panZoom => _viewportNotifier.value;

  /// Current draggable-point parameter bundle. Starts at
  /// [PlotParameters.empty] until a drag updates it.
  PlotParameters get parameters => _parameters.value;

  /// The part of the plane that is on the screen, with the pan and zoom
  /// applied. Throws [StateError] if not attached.
  ViewportSpec get renderedBounds => _attached.renderedBounds;

  /// The canvas position of the data point [world], in logical pixels from the
  /// top left corner of the plot.
  ///
  /// This and the four methods below throw a [StateError] before the plot has
  /// been laid out.
  Offset worldToCanvas(Offset world, {YAxisSide yAxis = YAxisSide.left}) =>
      _view.worldToCanvas(world, yAxis);

  /// The data point at the position [canvas], read off the vertical axis
  /// [yAxis].
  Offset canvasToWorld(Offset canvas, {YAxisSide yAxis = YAxisSide.left}) =>
      _view.canvasToWorld(canvas, yAxis);

  /// The crossing of the visible grid next to the data point [world], or [world]
  /// itself when the plot has no grid.
  ///
  /// With [withMinor], the visible minor lines count too.
  Offset snapToGrid(Offset world, {bool withMinor = false}) =>
      GridPoints(_view, withMinor: withMinor).nearest(world) ?? world;

  /// The series at the position [canvas]: the one whose line or point is nearest
  /// within [radius] pixels, or else the topmost filled shape there.
  SnapResult? hitTest(Offset canvas, {double radius = 10}) {
    final view = _view;
    final frame = _frame.value;
    if (frame == null) return null;
    return PlotPainterUtils.findSeriesAt(
      canvas,
      view.size,
      frame,
      view.config,
      view.panZoom,
      radius: radius,
    );
  }

  /// The series that are drawn entirely inside [canvas], as for a selection with
  /// a box.
  ///
  /// A series that leaves the view, such as a line, never is.
  List<PlotSeries> hitTestRect(Rect canvas) =>
      _seriesInside(canvas, _frame.value, _view);

  PlotRenderContext get _view =>
      _attached.view ??
      (throw StateError('The plot of this PlotController has no size yet.'));

  /// The current snap-to-curve result, or `null` if the cursor is
  /// not over a curve within the snap radius.
  /// `null` while no plot is attached.
  SnapResult? get cursorSnap => _cursorSnap.value;

  /// The currently selected point-of-interest paired with its series,
  /// or `null` when no POI is selected. See [signals] for the
  /// reactive notifier.
  ///
  /// `null` while no plot is attached.
  PoiHit? get activePoi => _activePoi.value;

  /// The selected series, in the order in which they were chosen. Empty when
  /// none is, and before the plot is there.
  ///
  /// There is at most one unless [PlotInteraction.enableMultiSelect] is on. Each
  /// is as the plot shows it now, also when it was edited after it was selected.
  List<PlotSeries> get selectedSeries {
    final selected = _selectedSeriesNotifier.value;
    final shown = _plotState?.series;
    if (selected.isEmpty || shown == null) return selected;
    return [
      for (final series in selected)
        shown.where(series.sameSeriesAs).firstOrNull ?? series,
    ];
  }

  /// Whether [series] is selected. An edited series still is when it kept its
  /// [PlotSeries.id].
  bool isSelected(PlotSeries series) =>
      _selectedSeriesNotifier.value.any(series.sameSeriesAs);

  /// Selects [series] and nothing else. An empty list clears the selection.
  ///
  /// Throws a [StateError] before the plot is there.
  void selectSeries(Iterable<PlotSeries> series) =>
      _attached.interactionHandler.selectSeries(series);

  /// Does what a press on the row of [series] in the legend does: takes it out of
  /// the selection, or selects it, next to the others when
  /// [PlotInteraction.enableMultiSelect] is on.
  ///
  /// Throws a [StateError] before the plot is there.
  void toggleSeries(PlotSeries series) =>
      _attached.interactionHandler.toggleSeries(series);

  /// Clears the current POI selection. Call this from a
  /// [PoiDetailCard.onDismiss] handler so the detail card goes
  /// away when the user taps blank space.
  ///
  /// Throws [StateError] if not attached.
  void clearPoiSelection() => _attached.interactionHandler.clearPoiSelection();

  /// Undoes the last viewport change and returns the restored [PanZoom], or
  /// `null` when there is nothing to undo. Throws [StateError] if not
  /// attached.
  PanZoom? undo() => _attached.undo();

  /// Re-applies the most recently undone viewport change and returns its
  /// [PanZoom], or `null` when there is none. Throws [StateError] if not
  /// attached.
  PanZoom? redo() => _attached.redo();

  /// Whether [undo] would return a non-null state. `false` when
  /// the controller is not attached.
  bool get canUndo => _plotState?.canUndo ?? false;

  /// Whether [redo] would return a non-null state. `false` when
  /// the controller is not attached.
  bool get canRedo => _plotState?.canRedo ?? false;

  /// Records the current viewport into the undo history, which
  /// [mutatePanZoom] doesn't do by itself. Throws [StateError] if not
  /// attached.
  void recordPanZoomHistory() => _attached.recordPanZoomHistory();

  /// The underlying undo history, for the package's own tests. Hosts use
  /// [canUndo], [canRedo], [undo] and [redo].
  @internal
  ViewHistory? get history => _plotState?.history;

  /// Zoom in by one step. Throws [StateError] if not attached.
  void zoomIn() => _attached.zoomIn();

  /// Zoom out by one step. Throws [StateError] if not attached.
  void zoomOut() => _attached.zoomOut();

  /// Reset the viewport to its default: the configured (smart-default
  /// or manual) bounds, or the autoFit result once applied — with no
  /// pan and no zoom. A [fitToData] (Home) excursion does not move the
  /// default, so Reset always returns here.
  /// Throws [StateError] if not attached.
  void resetViewport() => _attached.resetViewport();

  /// Moves the view to [target] in 300 ms, or at once for people who asked
  /// their device for less motion.
  /// Throws [StateError] if not attached.
  void animatePanZoom(PanZoom target) => _attached.animatePanZoom(target);

  /// Fits the viewport to contain the data of all currently configured
  /// series (the Home action). Temporary: [resetViewport] still returns
  /// to the default afterwards.
  /// Throws [StateError] if not attached.
  void fitToData() => _attached.fitToData();

  /// Shows the world rectangle `[xMin, xMax] x [yMin, yMax]` fully, centred.
  ///
  /// This is the absolute counterpart of [mutatePanZoom]: ask for a region of
  /// the plane instead of working out a pan/zoom. Pan/zoom has one zoom for
  /// both axes, so a region whose shape differs from the plot is fitted by its
  /// larger relative extent and the other axis shows extra margin (it is never
  /// stretched). To set the exact authored window, change `Plot(viewport:)`.
  ///
  /// [animate] (default `true`) animates and records the move in the undo
  /// history like a gesture; `false` jumps without recording, like
  /// [mutatePanZoom]. Throws [ArgumentError] for a non-finite or empty region
  /// and [StateError] if the controller is not attached or the plot has not
  /// been laid out yet.
  void zoomToRegion({
    required double xMin,
    required double xMax,
    required double yMin,
    required double yMax,
    bool animate = true,
  }) => _attached.zoomToRegion(
    xMin: xMin,
    xMax: xMax,
    yMin: yMin,
    yMax: yMax,
    animate: animate,
  );

  /// Toggle the fullscreen route. Throws [StateError] if not attached.
  void toggleFullscreen() => _attached.toggleFullscreen();

  /// Request keyboard focus for the plot. Throws [StateError] if not attached.
  void requestKeyboardFocus() => _attached.requestKeyboardFocus();

  /// Shows or hides the help overlay.
  void setHelpOverlayVisible(bool visible) =>
      _attached.setHelpOverlayVisible(visible);

  /// Escape hatch for advanced users. The [mutator] receives the
  /// current [PanZoom] and returns the new one. When
  /// [bypassClamp] is `false` (the default), the result is clamped
  /// via `PanZoom.clamp` before being applied —
  /// so NaN / inf / out-of-bounds values are sanitized. Set
  /// [bypassClamp] to `true` only when you need to write a raw value
  /// and are prepared to validate yourself.
  void mutatePanZoom(
    PanZoom Function(PanZoom current) mutator, {
    bool bypassClamp = false,
  }) => _attached.mutatePanZoom(mutator, bypassClamp: bypassClamp);

  /// Like [toPng], but gives the picture itself, for the caller to dispose.
  Future<ui.Image> toImage({
    Size? size,
    double devicePixelRatio = 1.0,
    PlotImageLegend legend = PlotImageLegend.none,
    PlotTheme? theme,
  }) => _attached.toImage(
    size: size,
    devicePixelRatio: devicePixelRatio,
    legend: legend,
    theme: theme,
  );

  /// Renders what the plot shows to a PNG of [size], or of its size on the
  /// screen, with [devicePixelRatio] pixels to each of its units.
  ///
  /// The [legend] is drawn when you say where. A [theme] such as
  /// [PlotTheme.print] replaces the one of the plot in the picture. Throws
  /// [StateError] if not attached.
  Future<Uint8List?> toPng({
    Size? size,
    double devicePixelRatio = 1.0,
    PlotImageLegend legend = PlotImageLegend.none,
    PlotTheme? theme,
  }) => _attached.toPng(
    size: size,
    devicePixelRatio: devicePixelRatio,
    legend: legend,
    theme: theme,
  );

  bool _disposed = false;

  /// Whether [dispose] has run; lets a deferred write skip a dead controller.
  @internal
  bool get isDisposed => _disposed;

  /// Releases the controller's notifiers and lets go of its plot. A second call
  /// does nothing.
  ///
  /// Whoever creates the controller disposes it; a [Plot] never does.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_plotState != null) {
      _plotState = null;
      notifyListeners();
    }
    _unmirror();
    _frame.dispose();
    _cursorSnap.dispose();
    _activePoi.dispose();
    _hoveredPoi.dispose();
    _pinnedPois.dispose();
    _selectedSeriesPosition.dispose();
    _cursor.dispose();
    _pointer.dispose();
    _parameters.dispose();
    _viewportNotifier.dispose();
    _selectedSeriesNotifier.dispose();
    _diagnostic.dispose();
    super.dispose();
  }
}
