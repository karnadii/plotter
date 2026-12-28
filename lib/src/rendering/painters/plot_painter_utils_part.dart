part of 'plot_painter.dart';

/// Finds the renderer of a series, and the series and points of interest at a
/// position.
abstract final class PlotPainterUtils {
  /// Returns the [SeriesRenderer] registered for [s]'s runtime subtype,
  /// or `null` when no renderer is registered.
  ///
  /// The renderers of the plot come before the built-in ones.
  static SeriesRenderer? rendererFor(PlotSeries s, {ResolvedConfig? config}) =>
      config?.renderers.rendererFor(s) ?? SeriesRendererRegistry.rendererFor(s);

  /// Resolves a renderer for a sampled value. Sample-type overrides in the
  /// per-plot set win over the source-series dispatch.
  static SeriesRenderer? rendererForSample(
    SampledSeries sampled, {
    ResolvedConfig? config,
  }) =>
      config?.renderers.rendererForSample(sampled) ??
      rendererFor(sampled.source);

  /// Returns the closest snap-to-curve hit for [canvasPosition],
  /// or `null` when snap-to-curve is disabled (and [forceSnap]
  /// is `false`) or no curve is within
  /// [PlotConstants.maxCurveSnapDistance] pixels.
  ///
  /// Some renderers (Point, Data, Contour) report their nearest hit at
  /// any distance; this helper is the single place that enforces the
  /// snap radius for every series. [forceSnap] bypasses both the enable
  /// flag and the distance filter so an in-progress drag keeps tracking
  /// its curve even when the pointer wanders beyond the radius.
  ///
  /// When [targetSeries] is provided, only that series is
  /// considered; otherwise every series in [frame] is that [where] accepts.
  static SnapResult? findSnapResult(
    Offset canvasPosition,
    Size size,
    PlotFrame frame,
    ResolvedConfig config,
    PanZoom panZoom, {
    bool forceSnap = false,
    PlotSeries? targetSeries,
    bool Function(PlotSeries series)? where,
  }) {
    if (!config.interaction.enableSnapToCurve && !forceSnap) {
      return null;
    }

    final ctx = PlotRenderContext(config, panZoom, size);

    SnapResult? best;
    for (final s in frame.series) {
      if (!s.source.visible) continue;
      if (targetSeries != null && s.source != targetSeries) continue;
      if (where != null && !where(s.source)) continue;
      final renderer = rendererForSample(s, config: config);
      if (renderer == null) continue;

      final result = renderer.snapTo(canvasPosition, ctx, s);
      if (result == null) continue;
      // Point/Data/Contour renderers return their nearest hit at any
      // distance. Reject anything outside the snap radius so a lone
      // such series cannot hijack hover everywhere. The drag path
      // (forceSnap) deliberately tracks the curve beyond the radius.
      if (!forceSnap &&
          result.pixelDistance > PlotConstants.maxCurveSnapDistance) {
        continue;
      }
      if (best == null || result.pixelDistance < best.pixelDistance) {
        best = result;
      }
    }
    return best;
  }

  /// The series at [canvasPosition]: the one with the nearest line or point
  /// within [radius] pixels, or else the topmost one whose filled area is there.
  static SnapResult? findSeriesAt(
    Offset canvasPosition,
    Size size,
    PlotFrame frame,
    ResolvedConfig config,
    PanZoom panZoom, {
    double radius = 10,
  }) {
    final line = findSnapResult(
      canvasPosition,
      size,
      frame,
      config,
      panZoom,
      forceSnap: true,
    );
    if (line != null && line.pixelDistance <= radius) return line;
    final ctx = PlotRenderContext(config, panZoom, size);
    for (final sampled in frame.series.reversed) {
      if (!sampled.source.visible) continue;
      final renderer = rendererForSample(sampled, config: config);
      if (renderer == null || !renderer.covers(canvasPosition, ctx, sampled)) {
        continue;
      }
      final world = ctx.canvasToWorld(canvasPosition, sampled.source.yAxis);
      return SnapResult(
        x: world.dx,
        y: world.dy,
        pixelDistance: 0,
        series: sampled.source,
      );
    }
    return null;
  }

  /// Whether [series]'s POIs should be visible / tappable right now.
  ///
  /// Combines the per-series gate (`SeriesStyle.showPois`)
  /// with the `PlotInteraction.poiVisibility` configuration and the
  /// selected series state.
  static bool isPoiVisible(
    PlotSeries series,
    PoiVisibility visibility,
    List<PlotSeries> selectedSeries,
  ) => poi_vis.isPoiVisible(series, visibility, selectedSeries);

  /// Returns the closest labeled point-of-interest to
  /// [canvasPosition], paired with its series, or `null` when curve
  /// snapping is disabled, the POI is not visible, or no POI is
  /// within [maxRadius] pixels.
  ///
  /// POI hit testing runs *after* a successful series snap so
  /// the tap can distinguish "I tapped this labeled marker" from
  /// "I tapped the curve itself near a marker". A POI takes
  /// priority over a generic curve hit at the same distance.
  static PoiHit? findPoiHit(
    Offset canvasPosition,
    Size size,
    PlotFrame frame,
    ResolvedConfig config,
    PanZoom panZoom, {
    double maxRadius = 20.0,
  }) {
    // Mirror the renderer's marker gate at
    // function_series_renderer.dart:79-84 — markers are drawn only when
    // curve-snap is enabled AND the series' POIs are visible. A marker
    // that isn't drawn can't be tapped.
    if (!config.interaction.enableSnapToCurve) return null;

    final ctx = PlotRenderContext(config, panZoom, size);
    PoiHit? best;
    double bestDistSq = maxRadius * maxRadius;
    final globalVisibility = config.interaction.poiVisibility;
    for (final s in frame.series) {
      if (!s.source.visible) continue;
      // Capability path: host samples can expose POIs without being a
      // built-in SampledCurveSeries.
      final customPois = s.pointsOfInterest;
      if (customPois.isNotEmpty) {
        if (!isPoiVisible(s.source, globalVisibility, config.selectedSeries)) {
          continue;
        }
        for (final hit in customPois) {
          final px = ctx.mapX(hit.x);
          final py = ctx.mapYForAxis(hit.y, s.source.yAxis);
          final dx = px - canvasPosition.dx;
          final dy = py - canvasPosition.dy;
          final d2 = dx * dx + dy * dy;
          if (d2 <= bestDistSq) {
            bestDistSq = d2;
            best = PoiHit(point: hit, series: s.source);
          }
        }
        continue;
      }
      if (s is! SampledCurveSeries) continue;
      // Per-series half of the renderer's gate: the global
      // `PlotInteraction.poiVisibility` mode plus the selection state.
      if (!isPoiVisible(s.source, globalVisibility, config.selectedSeries)) {
        continue;
      }
      final curve = s.curve;
      final hit = curve.findPoiHit(
        canvasPosition,
        ctx,
        s.source.yAxis,
        maxRadius: maxRadius,
      );
      if (hit == null) continue;
      final px = ctx.mapX(hit.x);
      final py = ctx.mapYForAxis(hit.y, s.source.yAxis);
      final dx = px - canvasPosition.dx;
      final dy = py - canvasPosition.dy;
      final d2 = dx * dx + dy * dy;
      if (d2 <= bestDistSq) {
        bestDistSq = d2;
        best = PoiHit(point: hit, series: s.source);
      }
    }
    return best;
  }
}
