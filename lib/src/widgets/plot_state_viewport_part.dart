part of 'plot.dart';

extension _PlotStateViewportExt on _PlotState {
  void _fitToDataBody() {
    final fitted = _fitted(
      vp.ViewportSpec(lockAspectRatio: _userViewport.lockAspectRatio),
    );
    if (fitted == null || !mounted) return;
    _moveTo((bounds: fitted, panZoom: const PanZoom()));
  }

  /// The bounds of [wanted], with the left out ones around the series.
  vp.ViewportSpec? _fitted(vp.ViewportSpec wanted) {
    // Curves without an end are shown over the x range that was asked for.
    final config = _resolvedConfig.copyWith(viewport: _userViewport);
    final sampler = _sampler;
    final frame = _frame;
    return switch (sampler) {
      SyncExpressionSampler() => sampler.fit(
        PlotSampleRequest(
          spec: widget.spec,
          config: config,
          panZoom: const PanZoom(),
          size: _lastCanvasSize ?? const Size(400, 300),
          parameters: widget.parameters,
          revision: 0,
        ),
        viewport: wanted,
      ),
      _ when frame != null => fitFrame(
        frame,
        viewport: wanted,
        window: _userViewport,
        scale: config.scale,
      ),
      _ => null,
    };
  }

  void _moveTo(ViewPosition target, {bool isReplay = false}) => _viewportManager
      .moveTo(target, canvas: _lastCanvasSize, isReplay: isReplay);

  /// Records what is still on its way, so that undo goes back from there.
  void _recordPending() {
    _recordWheel();
    if (_viewportManager.hasUnrecordedMove) {
      _history.record(_viewportManager.goal);
    }
  }

  void _zoomToRegionBody(
    double xMin,
    double xMax,
    double yMin,
    double yMax,
    bool animate,
  ) {
    if (!(xMin.isFinite && xMax.isFinite && yMin.isFinite && yMax.isFinite) ||
        xMin == xMax ||
        yMin == yMax) {
      throw ArgumentError(
        'zoomToRegion needs a finite region with a non-zero width and height; '
        'got x: $xMin..$xMax, y: $yMin..$yMax.',
      );
    }
    final canvas = _lastCanvasSize;
    if (canvas == null || canvas.isEmpty) {
      throw StateError(
        'zoomToRegion needs a laid-out plot; call it after the first frame.',
      );
    }
    final target = _viewportManager.positionForRegion(
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
      canvasSize: canvas,
    );
    if (animate) {
      _viewportManager.animateTo(target);
    } else {
      _viewportManager.setViewport(target);
    }
  }
}
