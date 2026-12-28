part of 'plot_controller.dart';

/// Imperative handle for a mounted [Plot] widget.
///
/// [PlotState] is what a [PlotController] talks to. It exposes
/// the live viewport (read-only `viewport` getter + reactive
/// `panZoomSignal`), helpers to toggle the fullscreen route and
/// the help overlay, imperative viewport verbs (`animatePanZoom`,
/// `mutatePanZoom`, `zoomIn`, `zoomOut`,
/// `resetViewport`), and methods to capture the current frame as
/// a [ui.Image] or PNG bytes.
///
/// There is no public constructor; obtain a [PlotState] by
/// attaching a [PlotController] to a [Plot] via
/// `Plot(controller: ...)` and reading `controller.plotState`.
///
/// The raw [ViewportManager] handle is intentionally **not**
/// exposed — that would let callers call `dispose()` or
/// `updateConfig()` directly and break the manager's invariants.
/// Drive the viewport through the imperative verbs above.
///
/// Memory ownership: the returned [ui.Image] from [toImage]
/// must be disposed by the caller; PNG bytes returned from
/// [toPng] are plain Dart objects and do not need disposal.
abstract class PlotState {
  /// The current pan/zoom state. Read-only; mutate through
  /// [animatePanZoom], [mutatePanZoom], or one of the imperative verbs.
  PanZoom get panZoom;

  /// The coordinate bounds used by the most recent render.
  ///
  /// Pre-first-paint, falls back to the configured [ViewportSpec].
  /// For reactive reads use [panZoomSignal] instead.
  ViewportSpec get renderedBounds;

  /// The view as it is now, with its size, or null before the first layout.
  @internal
  PlotRenderContext? get view;

  /// The series that the plot has now.
  @internal
  List<PlotSeries> get series;

  /// Reactive notifier for [panZoom]. Fires on every pan, zoom, and
  /// animation tick. Equivalent to
  /// `ValueListenable<PanZoom>` from the underlying
  /// [ViewportManager] but exposed through the PlotState surface.
  ValueListenable<PanZoom> get panZoomSignal;

  /// The interaction handler: gesture and selection internals, owned by the
  /// plot. Hosts observe the same state through `PlotController.signals`.
  @internal
  InteractionHandler get interactionHandler;

  /// Reactive notifier for the current draggable-point parameter
  /// bundle. Fires when a draggable point moves. Subscribe via
  /// `addListener` or `ListenableBuilder`.
  ValueListenable<PlotParameters> get parametersSignal;

  /// Push or pop the fullscreen route for this plot.
  void toggleFullscreen();

  /// Request keyboard focus so arrow keys and shortcuts work.
  void requestKeyboardFocus();

  /// Apply a mutator function to the viewport for imperative
  /// viewport changes. The [mutator] receives the current
  /// [PanZoom] and returns the new one. When [bypassClamp]
  /// is `false` (the default), the result is clamped via
  /// `PanZoom.clamp` before being applied.
  ///
  /// To set the viewport to a specific value, pass an
  /// ignore-the-input mutator: `mutatePanZoom((_) => next)`.
  void mutatePanZoom(
    PanZoom Function(PanZoom current) mutator, {
    bool bypassClamp = false,
  });

  /// Moves the view to [target], see [PlotController.animatePanZoom].
  /// The animation can be cancelled by another pan/zoom/animate call.
  void animatePanZoom(PanZoom target);

  /// Imperative zoom in by one step. Equivalent to calling
  /// `mutatePanZoom((v) => v.copyWith(zoom: v.zoom * 1.5))`.
  void zoomIn();

  /// Imperative zoom out by one step.
  void zoomOut();

  /// Reset the viewport to its default state (no pan, zoom 1.0).
  void resetViewport();

  /// Show or hide the keyboard-shortcut help overlay. Pass `true` to
  /// show, `false` to hide. The overlay is otherwise opened via the
  /// help button in the control dock.
  void setHelpOverlayVisible(bool visible);

  /// Fits the viewport to contain the data of all currently configured series.
  void fitToData();

  /// Shows the world rectangle `[xMin, xMax] x [yMin, yMax]` fully, centred.
  /// See [PlotController.zoomToRegion].
  void zoomToRegion({
    required double xMin,
    required double xMax,
    required double yMin,
    required double yMax,
    bool animate,
  });

  /// Renders the plot to an off-screen [ui.Image]. The caller
  /// owns the image and **must** call `image.dispose()` to release
  /// GPU resources. Prefer [toPng] when bytes are enough.
  Future<ui.Image> toImage({
    Size? size,
    double devicePixelRatio,
    PlotImageLegend legend,
    PlotTheme? theme,
  });

  /// Renders the plot to PNG bytes. Disposal is handled
  /// internally; the returned `Uint8List` does not need disposal.
  Future<Uint8List?> toPng({
    Size? size,
    double devicePixelRatio,
    PlotImageLegend legend,
    PlotTheme? theme,
  });

  /// The current snap-to-curve result, or `null` if the cursor is
  /// not over a curve within the snap radius. Updated by the
  /// interaction layer on every pointer move. The result's [SnapResult.series]
  /// is the curve nearest the cursor and [SnapResult.x]/[SnapResult.y]
  /// are world-space coordinates of the hit point — use these to
  /// build a per-curve hover tooltip.
  SnapResult? get snapResult;

  /// Reactive notifier for [snapResult]. Subscribe with a
  /// `ListenableBuilder` or `addListener` to react to cursor
  /// hover / leave events without reaching into
  /// `interactionHandler` directly.
  ValueListenable<SnapResult?> get snapResultSignal;

  /// The currently selected point-of-interest paired with its
  /// series, or `null` when no POI is selected. Set on tap of a
  /// labeled POI marker; cleared by
  /// [InteractionHandler.clearPoiSelection]. See
  /// [selectedPoiSignal] for the reactive notifier.
  PoiHit? get activePoi;

  /// Reactive notifier for [activePoi]. Subscribe with a
  /// `ListenableBuilder` or `addListener` to react to taps on
  /// labeled markers without reaching into `interactionHandler`.
  ValueListenable<PoiHit?> get selectedPoiSignal;

  /// The most recently sampled [PlotFrame], or `null` if the
  /// sampler hasn't completed yet (e.g. before the first frame
  /// or while an async sampler is in flight). Tests and
  /// imperative consumers use this to read the actual rendered
  /// geometry — series samples, interest points, fitted
  /// viewport — instead of relying on the input spec.
  PlotFrame? get frame;

  /// Undoes the last viewport change (pan/zoom/reset), if any.
  /// Returns the new [PanZoom] after undoing, or `null` when
  /// the history is empty. Animates to the new state.
  PanZoom? undo();

  /// Re-applies the most recently undone viewport change, if any.
  /// Returns the new [PanZoom] after redoing, or `null`
  /// when the redo stack is empty. Animates to the new state.
  PanZoom? redo();

  /// Whether [undo] would return a non-null state. `false` when
  /// the controller is not attached.
  bool get canUndo;

  /// Whether [redo] would return a non-null state. `false` when
  /// the controller is not attached.
  bool get canRedo;

  /// Records the current viewport into the undo history. The plot
  /// calls this automatically at the end of user gestures; expose
  /// it so callers can capture a state before a programmatic
  /// [PlotController.mutatePanZoom] if they want it to be undoable.
  void recordPanZoomHistory();

  /// The underlying undo history, for the package's own tests.
  @internal
  ViewHistory? get history;
}
