import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../rendering/resolved_config.dart';
import '../rendering/plot_render_context.dart';
import '../frame/plot_frame.dart';
import '../series/plot_series.dart';
import '../rendering/painters/plot_painter.dart';
import '../rendering/interfaces/series_renderer.dart';
import '../config/drag_mode.dart';
import '../config/draggable_point.dart';
import '../sampling/formula_check.dart';
import '../series/plot_parameters.dart';
import '../frame/poi_hit.dart';
import '../core/enums.dart';
import 'drag_constraint.dart';
import 'plot_tool.dart';
import 'identity_value_notifier.dart';
import 'viewport_manager.dart';
import '../rendering/pan_zoom.dart';

part 'gesture_pan_zoom_controller.dart';
part 'interaction_keyboard_controller.dart';
part 'snap_and_probe_controller.dart';
part 'interaction_handler_poi_state_part.dart';
part 'point_moving_part.dart';

/// Owns the [ValueNotifier]s backing mouse position, snap result,
/// selection rect, pan/zoom state, and cursor shape (each exposed
/// via a [ValueListenable] getter). Delegates viewport mutations to
/// [ViewportManager]. Instantiated once per [PlotState] and wired
/// via [GestureDetector] and [Focus] in the widget tree.
class InteractionHandler with _PoiSelectionState {
  final ViewportManager _viewportManager;

  /// Parameter notifier owned by [PlotController]; the handler
  /// writes to it when a draggable point moves. Kept as a
  /// [ValueNotifier] reference (rather than a fresh local) so
  /// listeners registered on the controller observe drag updates.
  final ValueNotifier<PlotParameters> _parameters;
  final bool _ownsParameters;

  /// Reactive listenable for the live parameter values; notifies when a
  /// draggable point mutation updates the controller's notifier.
  ValueListenable<PlotParameters> get parametersSignal => _parameters;

  final _mousePosition = ValueNotifier<Offset?>(null);
  final _isMouseOver = ValueNotifier<bool>(false);
  final _snapResult = ValueNotifier<SnapResult?>(null);
  final _isSelecting = ValueNotifier<bool>(false);
  final _selectionStart = ValueNotifier<Offset?>(null);
  final _selectionCurrent = ValueNotifier<Offset?>(null);
  final _isPanning = ValueNotifier<bool>(false);
  final _isPinching = ValueNotifier<bool>(false);
  final _pinchFocalPoint = ValueNotifier<Offset?>(null);
  final ValueNotifier<List<PlotSeries>> _selectedSeries;
  final bool _ownsSelectedSeries;
  DraggablePoint? _activeDragPoint;
  DraggablePoint? _pointerDownDraggable;

  /// The last tap and the selection before it, as long as a second tap makes
  /// it a double tap.
  ({
    Offset at,
    PlotSeries? hit,
    List<PlotSeries> series,
    List<PoiHit> pois,
    PoiHit? poi,
  })?
  _firstTap;
  Timer? _firstTapTimer;
  SnapResult? _activeDragSnap;

  /// Where the pointer that starts the next drag went down.
  Offset? _pointerDownAt;

  /// The last position of the drag that the tool took, or null between them.
  PlotPointer? _toolDrag;

  PlotTool? _tool;

  /// What taps and drags on the canvas do instead of the usual.
  set tool(PlotTool? value) {
    if (value == _tool) return;
    _tool = value;
    _recompute();
  }

  final _isDraggingSnap = ValueNotifier<bool>(false);

  /// Listenable for whether the user is mid-drag along a snapped curve.
  ValueListenable<bool> get isDraggingSnapSignal => _isDraggingSnap;

  /// Whether the user is currently dragging along a snapped curve.
  bool get isDraggingSnap => _isDraggingSnap.value;

  /// Listenable for the latest canvas-space cursor position (or `null`).
  ValueListenable<Offset?> get mousePositionSignal => _mousePosition;

  /// Listenable for whether the pointer is currently over the plot canvas.
  ValueListenable<bool> get isMouseOverSignal => _isMouseOver;

  /// Listenable for the current snap-to-curve result, if any.
  ValueListenable<SnapResult?> get snapResultSignal => _snapResult;

  /// Listenable for whether a zoom-to-rect selection is in progress.
  ValueListenable<bool> get isSelectingSignal => _isSelecting;

  /// Listenable for the zoom-to-rect selection's start corner.
  ValueListenable<Offset?> get selectionStartSignal => _selectionStart;

  /// Listenable for the zoom-to-rect selection's current corner.
  ValueListenable<Offset?> get selectionCurrentSignal => _selectionCurrent;

  /// Listenable for whether the user is panning the viewport.
  ValueListenable<bool> get isPanningSignal => _isPanning;

  /// Listenable for whether a multi-finger pinch gesture is active.
  ValueListenable<bool> get isPinchingSignal => _isPinching;

  /// Listenable for the pinch gesture's focal point in canvas coordinates.
  ValueListenable<Offset?> get pinchFocalPointSignal => _pinchFocalPoint;

  /// Listenable for the selected series, in the order in which they were chosen.
  ValueListenable<List<PlotSeries>> get selectedSeriesSignal => _selectedSeries;

  /// Latest canvas-space cursor position, or `null` when the pointer is outside.
  Offset? get mousePosition => _mousePosition.value;

  /// Whether the pointer is currently over the plot canvas.
  bool get isMouseOver => _isMouseOver.value;

  /// Current snap-to-curve hit, or `null` when none applies.
  SnapResult? get snapResult => _snapResult.value;

  /// Whether a zoom-to-rect selection is in progress.
  bool get isSelecting => _isSelecting.value;

  /// Canvas-space corner where the current zoom-to-rect selection began.
  Offset? get selectionStart => _selectionStart.value;

  /// Canvas-space corner where the zoom-to-rect selection currently is.
  Offset? get selectionCurrent => _selectionCurrent.value;

  /// Whether the user is panning the viewport.
  bool get isPanning => _isPanning.value;

  /// Whether a multi-finger pinch gesture is currently active.
  bool get isPinching => _isPinching.value;

  /// Canvas-space focal point of the current pinch gesture, if any.
  Offset? get pinchFocalPoint => _pinchFocalPoint.value;

  /// The selected series; empty when none is.
  List<PlotSeries> get selectedSeries => _selectedSeries.value;

  /// Optional callback invoked at the end of every gesture with
  /// `true` if the gesture changed the viewport. The plot uses
  /// this to record an undo entry on user pan/zoom completion.
  void Function(bool changed)? onGestureEnd;

  /// Optional callback invoked right before a programmatic
  /// viewport reset (R key, double-tap). The plot uses this to
  /// push the current state onto the undo history before the
  /// reset clobbers it.
  void Function()? onBeforeReset;

  /// Host reset operation, when home bounds may differ from current bounds.
  VoidCallback? onResetViewport;

  void _resetViewport() {
    onBeforeReset?.call();
    final reset = onResetViewport ?? _viewportManager.resetViewport;
    reset();
  }

  /// Optional callback invoked when the user requests an undo
  /// (Ctrl/Cmd+Z) or a redo (Ctrl/Cmd+Shift+Z or Ctrl+Y). The
  /// `isRedo` flag tells the callback which direction.
  void Function(bool isRedo)? onUndoRedo;

  /// Optional callback invoked when the user presses the `?` key
  /// (US QWERTY position). The plot wires this to toggle the help
  /// overlay on or off — same as tapping the `?` dock button.
  VoidCallback? onToggleHelp;

  /// Called for `Esc`. It closes the help, the selection or the fullscreen page
  /// and returns whether there was one. If not, the key goes on to the app.
  bool Function()? onDismiss;

  /// The view at the start of the current drag or pinch, or null between them.
  PanZoom? get gestureStartViewport => _gestureStart?.view;

  /// Where the current drag or pinch began, and what the plot showed then.
  ({PanZoom view, Offset focalPoint})? _gestureStart;

  /// Whether a finger moves the view, a point or what a tool draws.
  bool get isHeld =>
      _gestureStart != null || _isDraggingDraggable.value || _toolDrag != null;

  /// Canvas size captured at the start of a zoom-to-rect gesture.
  Size? _selectionCanvasSize;

  /// Set to `true` when a gesture callback mutates the viewport.
  bool _viewportChangedDuringGesture = false;

  /// Alpha (0..1) applied to a non-selected series when another is selected.
  static const double dimmedAlpha = 0.15;

  /// Extra pixel slack added to a [DraggablePoint]'s radius for hover hits.
  static const double kDraggableHoverTolerance = 5.0;

  /// Extra pixel slack added to a [DraggablePoint]'s radius for drag-start hits.
  static const double kDraggableDragTolerance = 15.0;

  /// Maximum pixel distance from the curve at which a tap still snaps to it.
  static const double kTapSnapRadius = 30.0;

  DraggablePoint? _hitTestDraggable(
    Offset localPosition,
    Size size,
    List<DraggablePoint> draggablePoints,
    PlotParameters parameters,
    double tolerance,
  ) {
    if (draggablePoints.isEmpty) return null;
    // Per-event allocation was flagged here once as a potential GC pressure
    // source at 60 Hz hover. Microbench settled it: PlotRenderContext costs
    // ~5.12 µs/call on hover, ~3.41 µs/call on pinch
    // (test/benchmarks/gesture_context_benchmark_test.dart).
    final ctx = PlotRenderContext(_config, _viewportManager.panZoom, size);
    DraggablePoint? best;
    var bestDist = double.infinity;
    for (final dp in draggablePoints) {
      final px = parameters.values[dp.xParam];
      final py = parameters.values[dp.yParam];
      if (px == null || py == null) continue;
      final cx = ctx.mapX(px);
      final cy = ctx.mapYForAxis(py, YAxisSide.left);
      final dist = (Offset(cx, cy) - localPosition).distance;
      if (dist <= dp.radius + tolerance && dist < bestDist) {
        best = dp;
        bestDist = dist;
      }
    }
    return best;
  }

  final ValueNotifier<bool> _isHoveringDraggable = ValueNotifier(false);
  final ValueNotifier<bool> _isDraggingDraggable = ValueNotifier(false);

  /// Reactive notifier for the mouse cursor shape.
  ///
  /// Derived from the booleans below; recomputed eagerly on every
  /// change rather than lazily on read. Cheap (a single switch) and
  /// keeps the cursor widget's `ListenableBuilder` semantics simple.
  late final ValueNotifier<MouseCursor> _cursor = ValueNotifier(
    _computeCursor(),
  );

  /// Listenable for the computed mouse cursor shape, recomputed eagerly on
  /// state changes so overlay widgets can subscribe via `ListenableBuilder`.
  ValueListenable<MouseCursor> get cursorSignal => _cursor;

  /// Set by [dispose] so a second call is a no-op. See the
  /// idempotency note on `ViewportManager.dispose` — the same
  /// pattern: ValueNotifier.dispose() asserts in debug when
  /// invoked twice.
  bool _disposed = false;

  /// Wires the handler to the supplied [ViewportManager], the controller's
  /// parameter notifier, and the controller's selected-series notifier.
  /// Installs the recompute listener for [cursorSignal].
  InteractionHandler(
    this._viewportManager,
    this._parameters,
    ValueNotifier<List<PlotSeries>> selectedSeriesNotifier, {
    bool ownsParameters = false,
    bool ownsSelectedSeries = false,
  }) : _selectedSeries = selectedSeriesNotifier,
       _ownsParameters = ownsParameters,
       _ownsSelectedSeries = ownsSelectedSeries {
    void recompute() => _cursor.value = _computeCursor();
    _isSelecting.addListener(recompute);
    _isDraggingDraggable.addListener(recompute);
    _isHoveringDraggable.addListener(recompute);
    _isPanning.addListener(recompute);
    _isMouseOver.addListener(recompute);
    _hoveredPoi.addListener(recompute);
    _viewportManager.configSignal.addListener(recompute);
    _recompute = recompute;
  }

  /// Convenience for tests / callers that don't share the
  /// controller's notifier. Each call gets its own private
  /// [ValueNotifier]; listeners see only that handler's writes.
  factory InteractionHandler.local(ViewportManager viewportManager) =>
      InteractionHandler(
        viewportManager,
        ValueNotifier<PlotParameters>(PlotParameters.empty),
        IdentityValueNotifier<List<PlotSeries>>(const []),
        ownsParameters: true,
        ownsSelectedSeries: true,
      );

  late final void Function() _recompute;

  ResolvedConfig get _config => _viewportManager.config;

  /// The current zoom-to-rect selection rectangle, or `null` when no
  /// selection is in progress or it lacks both corners.
  Rect? get selectionRect {
    if (isSelecting && selectionStart != null && selectionCurrent != null) {
      return Rect.fromPoints(selectionStart!, selectionCurrent!);
    }
    return null;
  }

  /// The crosshair position to render, or `null` when the crosshair is
  /// disabled or the pointer is outside the canvas.
  Offset? get effectiveCrosshair {
    return isMouseOver && _config.interaction.enableCrosshair
        ? mousePosition
        : null;
  }

  /// The snap-to-curve result to render, or `null` when snap-to-curve is
  /// disabled or the pointer is outside the canvas.
  SnapResult? get effectiveSnap {
    return isMouseOver && _config.interaction.enableSnapToCurve
        ? snapResult
        : null;
  }

  /// Selects [series] and nothing else. An empty list clears the selection.
  ///
  /// The backing notifier compares by IDENTITY ([IdentityValueNotifier]):
  /// series types are typically Equatable, so a plain [ValueNotifier]
  /// would skip its notification when the selection moves between two
  /// STRUCTURALLY equal series (distinct instances). Identity comparison
  /// makes every real selection change notify exactly once, and the check
  /// below keeps it quiet when the same series are selected again.
  void selectSeries(Iterable<PlotSeries> series, {Offset? position}) {
    final next = List<PlotSeries>.unmodifiable(series);
    final current = selectedSeries;
    var isSame = next.length == current.length;
    for (var i = 0; isSame && i < next.length; i++) {
      isSame = identical(next[i], current[i]);
    }
    if (!isSame) _selectedSeries.value = next;
    _selectedSeriesPosition.value = position;
  }

  /// Whether [series] is selected, by [PlotSeries.sameSeriesAs]: the same `id`,
  /// or without ids an equal series. Two identical series that need separate
  /// selection must carry different ids.
  bool isSelected(PlotSeries series) => selectedSeries.any(series.sameSeriesAs);

  /// Takes [series] out of the selection, or selects it: next to the others with
  /// [PlotInteraction.enableMultiSelect], in place of them without.
  void toggleSeries(PlotSeries series, {Offset? position}) {
    final others = selectedSeries.where((s) => !series.sameSeriesAs(s));
    if (isSelected(series)) {
      selectSeries(others);
    } else {
      selectSeries([
        if (_config.interaction.enableMultiSelect) ...others,
        series,
      ], position: position);
    }
  }

  /// Releases the handler's [ValueNotifier]s and removes listeners.
  /// Idempotent — a second call is a no-op.
  void dispose() {
    // Idempotent — a second call is a no-op. The
    // ValueNotifier.dispose() calls below assert when invoked
    // twice, so without the guard a re-dispose (e.g. a Plot
    // teardown that calls dispose() from both didUpdateWidget
    // and deactivate) throws in debug.
    if (_disposed) return;
    _disposed = true;
    _endDoubleTap();
    _isSelecting.removeListener(_recompute);
    _isDraggingDraggable.removeListener(_recompute);
    _isHoveringDraggable.removeListener(_recompute);
    _isPanning.removeListener(_recompute);
    _isMouseOver.removeListener(_recompute);
    _hoveredPoi.removeListener(_recompute);
    _viewportManager.configSignal.removeListener(_recompute);
    _mousePosition.dispose();
    _isMouseOver.dispose();
    _snapResult.dispose();
    _isSelecting.dispose();
    _selectionStart.dispose();
    _selectionCurrent.dispose();
    _isPanning.dispose();
    _isPinching.dispose();
    _pinchFocalPoint.dispose();
    if (_ownsParameters) _parameters.dispose();
    if (_ownsSelectedSeries) _selectedSeries.dispose();
    _isHoveringDraggable.dispose();
    _isDraggingDraggable.dispose();
    _selectedSeriesPosition.dispose();
    _selectedPoi.dispose();
    _hoveredPoi.dispose();
    _selectedPois.dispose();
    _isDraggingSnap.dispose();
    _cursor.dispose();
  }
}
