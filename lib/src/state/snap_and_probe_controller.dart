// Snap/probe and draggable pointer routing for [InteractionHandler].
// Draggable constraint math lives in `drag_constraint.dart`; these are
// the gesture entry points that share one pointer flow with snap/probe.
// Part of the same library, so private fields are reached directly.
part of 'interaction_handler.dart';

/// Snap/probe and draggable pointer routing for [InteractionHandler].
/// Draggable constraint math lives in `drag_constraint.dart`; these
/// are the shared pointer-flow entry points.
extension SnapAndProbeExt on InteractionHandler {
  MouseCursor _computeCursor() {
    if (_isSelecting.value) return SystemMouseCursors.cell;
    if (_isDraggingDraggable.value) return SystemMouseCursors.grabbing;
    if (_isHoveringDraggable.value) return SystemMouseCursors.click;
    if (_tool?.cursor case final cursor?) return cursor;
    if (_hoveredPoi.value != null) return SystemMouseCursors.click;
    if (_isPanning.value) return SystemMouseCursors.grabbing;
    if (_isMouseOver.value &&
        _viewportManager.configSignal.value.interaction.enableCrosshair) {
      return SystemMouseCursors.cell;
    }
    return MouseCursor.defer;
  }

  /// Updates hover state: cursor position, snap result, draggable-point
  /// hover, and POI hover, given the current [event] and canvas [size].
  void onHover(
    PointerEvent event,
    Size size,
    PlotFrame? frame, {
    List<DraggablePoint> draggablePoints = const [],
    PlotParameters parameters = PlotParameters.empty,
  }) {
    final hoveringDraggable =
        _hitTestDraggable(
          event.localPosition,
          size,
          draggablePoints,
          parameters,
          InteractionHandler.kDraggableHoverTolerance,
        ) !=
        null;

    final showPois = _config.interaction.poiVisibility != PoiVisibility.none;
    if (!_config.interaction.enableCrosshair &&
        !_config.interaction.enableSnapToCurve &&
        !hoveringDraggable &&
        !showPois) {
      _mousePosition.value = null;
      _isMouseOver.value = false;
      _snapResult.value = null;
      _isHoveringDraggable.value = false;
      _hoveredPoi.value = null;
      return;
    }

    _mousePosition.value = event.localPosition;
    _isMouseOver.value = true;
    _isHoveringDraggable.value = hoveringDraggable;

    if (hoveringDraggable) {
      _hoveredPoi.value = null;
      _snapResult.value = null;
      return;
    }

    final hoveredPoi = (frame != null && showPois)
        ? PlotPainterUtils.findPoiHit(
            event.localPosition,
            size,
            frame,
            _config.copyWith(selectedSeries: selectedSeries),
            _viewportManager.panZoom,
          )
        : null;
    _hoveredPoi.value = hoveredPoi;

    if (_config.interaction.enableSnapToCurve && frame != null) {
      _snapResult.value = PlotPainterUtils.findSnapResult(
        event.localPosition,
        size,
        frame,
        _config,
        _viewportManager.panZoom,
      );
    }
  }

  /// Clears hover state when the pointer leaves the plot canvas.
  void onExit(PointerEvent event) {
    _isMouseOver.value = false;
    _mousePosition.value = null;
    _snapResult.value = null;
    _isHoveringDraggable.value = false;
    _hoveredPoi.value = null;
  }

  /// Begins a snap-along-curve drag when the pointer lands within
  /// [kTapSnapRadius] of the current snap target, unless a [DraggablePoint]
  /// handle claims the pointer first.
  void onPointerDown(
    PointerDownEvent event,
    Size? size,
    PlotFrame? frame, {
    List<DraggablePoint> draggablePoints = const [],
    PlotParameters parameters = PlotParameters.empty,
  }) {
    _pointerDownDraggable = null;
    _pointerDownAt = event.localPosition;
    if (size != null && draggablePoints.isNotEmpty) {
      final hit = _hitTestDraggable(
        event.localPosition,
        size,
        draggablePoints,
        parameters,
        InteractionHandler.kDraggableDragTolerance,
      );
      if (hit != null) {
        _pointerDownDraggable = hit;
        _activeDragSnap = null;
        _isDraggingSnap.value = false;
        return;
      }
    }
    if (size != null &&
        _config.interaction.enableSnapToCurve &&
        _snapResult.value != null &&
        _snapResult.value!.pixelDistance < InteractionHandler.kTapSnapRadius &&
        frame != null) {
      _activeDragSnap = _snapResult.value;
      _isDraggingSnap.value = true;
    }
  }

  /// Lets go of what the pointer was holding.
  void onPointerUp(PointerUpEvent event) => _letGo();

  /// Lets go when the system takes the pointer away, for instance for a call.
  void onPointerCancel(PointerCancelEvent event) => _letGo();

  void _letGo() {
    _pointerDownDraggable = null;
    _activeDragSnap = null;
    _isDraggingSnap.value = false;
  }

  /// Handles a tap at once, and a second one near it as a double tap, which
  /// takes back what the first tap selected and resets the view.
  ///
  /// With [selects] off only the double tap counts.
  void onTap(
    TapUpDetails details,
    Size size,
    PlotFrame? frame, {
    bool selects = true,
  }) {
    final tool = _tool;
    if (tool?.onTap case final onTap?) {
      if (onTap(_pointerAt(details.localPosition, size, frame, tool!))) {
        _endDoubleTap();
        return;
      }
    }
    final first = _firstTap;
    _endDoubleTap();
    final hit = frame == null ? null : _seriesAt(details, size, frame);
    if (first != null &&
        _config.interaction.enableZoom &&
        _isDoubleTap(
          (details.localPosition - first.at).distance,
          first.hit,
          hit?.series,
        )) {
      _selectedSeries.value = first.series;
      _selectedPois.value = first.pois;
      _selectedPoi.value = first.poi;
      _resetViewport();
      return;
    }
    _firstTap = (
      at: details.localPosition,
      hit: hit?.series,
      series: selectedSeries,
      pois: _selectedPois.value,
      poi: _selectedPoi.value,
    );
    _firstTapTimer = Timer(kDoubleTapTimeout, _endDoubleTap);
    if (selects) _select(details, size, frame, hit);
  }

  /// Whether a second tap at [distance] from the first belongs to it. Two quick
  /// taps on two series that lie side by side are not one double tap.
  static bool _isDoubleTap(
    double distance,
    PlotSeries? first,
    PlotSeries? second,
  ) =>
      distance < kTouchSlop ||
      distance < kDoubleTapSlop &&
          (first == null || second == null || first.sameSeriesAs(second));

  SnapResult? _seriesAt(TapUpDetails details, Size size, PlotFrame frame) =>
      PlotPainterUtils.findSeriesAt(
        details.localPosition,
        size,
        frame,
        _config,
        _viewportManager.panZoom,
        radius: InteractionHandler.kTapSnapRadius,
      );

  /// What [tool] gets to know about the canvas position [at].
  PlotPointer _pointerAt(
    Offset at,
    Size size,
    PlotFrame? frame,
    PlotTool tool,
  ) {
    final ctx = PlotRenderContext(_config, _viewportManager.panZoom, size);
    final hit = frame == null
        ? null
        : PlotPainterUtils.findSeriesAt(
            at,
            size,
            frame,
            _config,
            _viewportManager.panZoom,
          );
    final world = ctx.canvasToWorld(at);
    return PlotPointer(
      canvas: at,
      world: world,
      snapped: snapPoint(
        ctx,
        world,
        tool.snapMode,
        withMinor: tool.snapToMinorGrid,
        nearestObject: () => hit == null || hit.series.yAxis != YAxisSide.left
            ? null
            : Offset(hit.x, hit.y),
      ),
      hit: hit,
    );
  }

  void _endDoubleTap() {
    _firstTapTimer?.cancel();
    _firstTapTimer = null;
    _firstTap = null;
  }

  /// Selects the point of interest near the tap, or else the series [hit], or
  /// nothing. A second tap on a point takes it out of the selection again.
  void _select(
    TapUpDetails details,
    Size size,
    PlotFrame? frame,
    SnapResult? hit,
  ) {
    if (isSelecting) return;
    if (frame == null) {
      selectSeries(const []);
      _selectedPoi.value = null;
      return;
    }

    final poi = PlotPainterUtils.findPoiHit(
      details.localPosition,
      size,
      frame,
      _config.copyWith(selectedSeries: selectedSeries),
      _viewportManager.panZoom,
    );
    if (poi != null) {
      final currentList = List<PoiHit>.from(_selectedPois.value);
      if (currentList.contains(poi)) {
        currentList.remove(poi);
      } else {
        currentList.add(poi);
      }
      _selectedPois.value = currentList;
      _selectedPoi.value = currentList.isNotEmpty ? currentList.last : null;
      return;
    }

    final hasModifier = _isShiftHeld() || _isCtrlHeld();
    final isMouse = switch (details.kind) {
      PointerDeviceKind.mouse || PointerDeviceKind.trackpad => true,
      _ => false,
    };
    // A finger has no key to hold, so each of its taps adds or takes out.
    final adds =
        _config.interaction.enableMultiSelect && (hasModifier || !isMouse);
    if (hit == null) {
      // With a key held down, a click that misses costs nothing.
      if (!(adds && hasModifier)) selectSeries(const []);
    } else if (adds) {
      toggleSeries(hit.series, position: details.localPosition);
    } else {
      selectSeries([hit.series], position: details.localPosition);
    }
    clearPoiSelection();
  }
}
