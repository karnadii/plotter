part of 'viewport_manager.dart';

/// The zoom of the buttons and the keyboard, and the limits of every zoom.
extension ViewportManagerZoomHelpers on ViewportManager {
  /// Multiplies the current zoom by 1.5 (animated).
  void zoomIn() {
    if (!config.interaction.enableZoom) return;
    animateTo(destination.copyWith(zoom: clampZoom(destination.zoom * 1.5)));
  }

  /// Divides the current zoom by 1.5 (animated).
  void zoomOut() {
    if (!config.interaction.enableZoom) return;
    animateTo(destination.copyWith(zoom: clampZoom(destination.zoom / 1.5)));
  }

  /// The pan/zoom that shows the world rectangle `[xMin, xMax] x [yMin, yMax]`
  /// (corners in any order) fully, centred, for a [canvasSize] canvas.
  ///
  /// Navigation state has one zoom for both axes, so a region whose aspect
  /// differs from the canvas is fitted by its larger extent, and the other axis
  /// shows more than asked for.
  PanZoom positionForRegion({
    required double xMin,
    required double xMax,
    required double yMin,
    required double yMax,
    required Size canvasSize,
  }) {
    final home = PlotRenderContext(
      config.copyWith(viewport: goal.bounds),
      const PanZoom(),
      canvasSize,
    );
    final x = _regionOf(config.scale.xScale, xMin, xMax);
    final y = _regionOf(config.scale.yScale, yMin, yMax);
    double zoomFor(double range, double length) =>
        clampZoom(length > 0 ? range / length : panZoom.zoom);
    return PanZoom(
      zoom: min(
        zoomFor(home.worldRangeX, x.length),
        zoomFor(home.worldRangeY, y.length),
      ),
      panX: x.center - home.worldCenterX,
      panY: y.center - home.worldCenterY,
    );
  }

  /// Center and length of a stretch of an axis in canvas distances.
  static ({double center, double length}) _regionOf(
    ScaleType scale,
    double a,
    double b,
  ) {
    var (low, high) = (min(a, b), max(a, b));
    if (scale == ScaleType.logarithmic) {
      final bounds = Transforms.logBounds(low, high);
      (low, high) = (bounds.min, bounds.max);
    }
    return (center: (low + high) / 2, length: high - low);
  }

  /// Clamps [zoom] to the configured [minZoom]/[maxZoom], unless
  /// [unboundedZoom] is set.
  double clampZoom(double zoom) => config.interaction.unboundedZoom
      ? zoom
      : zoom.clamp(config.interaction.minZoom, config.interaction.maxZoom);
}
