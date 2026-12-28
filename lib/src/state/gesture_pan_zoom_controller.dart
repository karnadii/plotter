// Pan/zoom, zoom-to-rectangle and keyboard gesture routing for
// [InteractionHandler]. Part of the same library as the state/signals,
// so private fields are reached directly and no behavior changes.
part of 'interaction_handler.dart';

/// Pan/zoom, zoom-to-rectangle and keyboard-free gesture routing
/// for [InteractionHandler]. Part of the same library as the state
/// and signals, so private fields are reached directly.
extension GesturePanZoomExt on InteractionHandler {
  /// Begins a scale (pan/pinch) gesture: captures focal point and viewport
  /// state at gesture start, detects draggable-point and zoom-to-rect
  /// starts, and initializes the pan/pinch flags.
  void onScaleStart(
    ScaleStartDetails details,
    Size? size, {
    List<DraggablePoint> draggablePoints = const [],
    PlotParameters parameters = PlotParameters.empty,
    PlotFrame? frame,
  }) {
    // Reset first: every early return below must still clear the flag,
    // or a stale true leaks into the next onScaleEnd() → onGestureEnd
    // and records a phantom history entry.
    // A move that this drag cuts short stays where it is, which is a step for
    // undo as well.
    _viewportChangedDuringGesture = _viewportManager.stopAnimation();
    _activeDragPoint = null;
    final pendingDraggable = _pointerDownDraggable;
    _pointerDownDraggable = null;

    if (details.pointerCount == 1 &&
        size != null &&
        draggablePoints.isNotEmpty) {
      final hit =
          (pendingDraggable != null &&
              draggablePoints.contains(pendingDraggable))
          ? pendingDraggable
          : _hitTestDraggable(
              details.localFocalPoint,
              size,
              draggablePoints,
              parameters,
              InteractionHandler.kDraggableDragTolerance,
            );
      if (hit != null) {
        _activeDragPoint = hit;
        _isDraggingDraggable.value = true;
        _activeDragSnap = null;
        _isDraggingSnap.value = false;
        _isPanning.value = false;
        return;
      }
    }

    final at = _pointerDownAt ?? details.localFocalPoint;
    _pointerDownAt = null;
    if (_tool case PlotTool(:final onDragStart?) && final tool
        when details.pointerCount == 1 && size != null) {
      final pointer = _pointerAt(at, size, frame, tool);
      if (onDragStart(pointer)) {
        _toolDrag = pointer;
        _activeDragSnap = null;
        _isDraggingSnap.value = false;
        _isPanning.value = false;
        return;
      }
    }

    if (_activeDragSnap != null) {
      _isPanning.value = false;
      return;
    }

    if (_config.interaction.enableZoomToRect && _isShiftHeld()) {
      onSelectionStart(details.localFocalPoint, size);
      return;
    }

    _isPanning.value = true;
    _isPinching.value = details.pointerCount >= 2;
    if (_isPinching.value) {
      _pinchFocalPoint.value = details.localFocalPoint;
    }

    _gestureStart = (
      view: _viewportManager.panZoom,
      focalPoint: details.localFocalPoint,
    );
  }

  /// Drives a scale gesture: handles snap-drag, draggable-point drag,
  /// zoom-to-rect updates, and computes the new viewport from the
  /// focal-point delta and pinch scale.
  void onScaleUpdate(
    ScaleUpdateDetails details,
    Size? size,
    PlotFrame? frame, {
    List<DraggablePoint> draggablePoints = const [],
    PlotParameters parameters = PlotParameters.empty,
    ValueChanged<PlotParameters>? onParametersChanged,
  }) {
    if (_toolDrag != null) {
      final tool = _tool;
      if (tool == null || size == null) return;
      final pointer = _pointerAt(details.localFocalPoint, size, frame, tool);
      _toolDrag = pointer;
      tool.onDragUpdate?.call(pointer);
      return;
    }

    if (_activeDragSnap != null && size != null && frame != null) {
      final res =
          PlotPainterUtils.findSnapResult(
            details.localFocalPoint,
            size,
            frame,
            _config,
            _viewportManager.panZoom,
            forceSnap: true,
            targetSeries: _activeDragSnap!.series,
          ) ??
          // The spec changed mid-gesture and the drag target is gone
          // from the new frame: fall back to the nearest series
          // rather than sticking to the stale snap. Re-points the
          // drag so the gesture keeps tracking live geometry.
          PlotPainterUtils.findSnapResult(
            details.localFocalPoint,
            size,
            frame,
            _config,
            _viewportManager.panZoom,
            forceSnap: true,
          );
      if (res != null) {
        _snapResult.value = res;
        _activeDragSnap = res;
      }
      _mousePosition.value = details.localFocalPoint;
      _isMouseOver.value = true;
      return;
    }

    if (_activeDragPoint != null && size != null) {
      _movePoint(
        _activeDragPoint!,
        PlotRenderContext(_config, _viewportManager.panZoom, size),
        cursor: details.localFocalPoint,
        parameters: parameters,
        frame: frame,
      );
      // Don't `return` — fall through to the pointer-tracking block
      // below so the crosshair + trace readout follow the cursor
      // while a handle is being dragged.
    }

    if (isSelecting) {
      onSelectionUpdate(details.localFocalPoint);
      return;
    }

    if (size == null) return;

    final shouldTrackPointer =
        _config.interaction.enableCrosshair ||
        _config.interaction.enableSnapToCurve;

    if (shouldTrackPointer) {
      _mousePosition.value = details.localFocalPoint;
      _isMouseOver.value = true;
    }

    final start = _gestureStart;
    if (start != null) {
      final interaction = _config.interaction;
      // The live number of fingers counts: with one lifted, or without zoom,
      // two fingers drag the view.
      final isPinching =
          _isPinching.value &&
          details.pointerCount >= 2 &&
          interaction.enableZoom;
      final next = PanZoom.clamp(
        _viewportManager.moved(
          start.view,
          size,
          from: start.focalPoint,
          to: interaction.enablePan
              ? details.localFocalPoint
              : start.focalPoint,
          zoom: isPinching ? start.view.zoom * details.scale : null,
        ),
        _config,
      );
      if (next != _viewportManager.panZoom) {
        _viewportChangedDuringGesture = true;
        _viewportManager.setViewport(next);
      }
    }

    if (shouldTrackPointer) {
      _snapResult.value = null;
    }
  }

  /// Ends the current scale gesture: clears transient state, fires
  /// [onGestureEnd], and returns `true` if the gesture changed the viewport.
  ///
  /// A zoom-to-rect selection propagates [onSelectionEnd]'s verdict, so
  /// a sub-threshold rect (click-sized, no zoom issued) reports
  /// unchanged instead of forcing a resample.
  bool onScaleEnd() {
    if (_toolDrag case final last?) {
      _toolDrag = null;
      _tool?.onDragEnd?.call(last);
    }
    _pointerDownDraggable = null;
    _activeDragPoint = null;
    _activeDragSnap = null;
    _isDraggingSnap.value = false;
    if (isSelecting) {
      return onSelectionEnd();
    }
    final changed = _viewportChangedDuringGesture;
    _isDraggingDraggable.value = false;
    _isPanning.value = false;
    _gestureStart = null;
    _isPinching.value = false;
    _pinchFocalPoint.value = null;
    _mousePosition.value = null;
    _isMouseOver.value = false;
    _snapResult.value = null;
    _viewportChangedDuringGesture = false;
    onGestureEnd?.call(changed);
    return changed;
  }

  /// Starts a zoom-to-rect selection at [localPosition] when
  /// `enableZoomToRect` is set; no-op otherwise.
  void onSelectionStart(Offset localPosition, Size? canvasSize) {
    if (!_config.interaction.enableZoomToRect) return;
    _isSelecting.value = true;
    _selectionStart.value = localPosition;
    _selectionCurrent.value = localPosition;
    _selectionCanvasSize = canvasSize;
  }

  /// Updates the current corner of the zoom-to-rect selection; no-op when
  /// no selection is in progress.
  void onSelectionUpdate(Offset localPosition) {
    if (!isSelecting) return;
    _selectionCurrent.value = localPosition;
  }

  /// Finishes the zoom-to-rect selection and animates the viewport to fit
  /// the selected rectangle (when it meets the minimum size).
  ///
  /// Returns `true` when the rect met the minimum size and a zoom was
  /// issued; `false` when the selection was sub-threshold (or missing)
  /// and nothing changed.
  bool onSelectionEnd() {
    if (!isSelecting) return false;

    final start = selectionStart;
    final end = selectionCurrent;
    final canvasSize = _selectionCanvasSize;

    _isSelecting.value = false;
    _selectionStart.value = null;
    _selectionCurrent.value = null;
    _selectionCanvasSize = null;

    if (start == null || end == null || canvasSize == null) return false;

    final rect = Rect.fromPoints(start, end);
    if (rect.width < 20 || rect.height < 20) return false;

    _zoomToRect(rect, canvasSize);
    return true;
  }

  void _zoomToRect(Rect rect, Size canvasSize) {
    // Build the render context once to avoid _getBounds running four separate times.
    final zoomCtx = PlotRenderContext(
      _config,
      _viewportManager.panZoom,
      canvasSize,
    );
    _viewportManager.animateTo(
      _viewportManager.positionForRegion(
        xMin: zoomCtx.unmapX(rect.left),
        xMax: zoomCtx.unmapX(rect.right),
        yMin: zoomCtx.unmapY(rect.bottom),
        yMax: zoomCtx.unmapY(rect.top),
        canvasSize: canvasSize,
      ),
    );
  }
}
