part of 'plot_painter.dart';

/// Single shared paint for curve-intersection markers. Allocating this in
/// the per-frame paint path created two objects (Paint + Color) per frame.
final Paint _intersectionMarkerPaint =
    PaintCache.instance.get('intersection.marker', Paint.new)
      ..style = PaintingStyle.fill
      ..color = Colors.grey.withAlpha(153);

/// Paints the series, their crossing points and the annotations.
///
/// This is the *static* part of the plot — no gesture state,
/// no crosshair, no selection pill. It is wrapped in
/// `RepaintBoundary` in the widget tree so the more
/// frequently-updated interactive overlay (selection,
/// crosshair, snap dot) can repaint on its own.
///
/// All paint errors are caught and reported via
/// [FlutterError.reportError] with `library: 'plotter'` so
/// that a single bad expression does not break the frame.
class StaticPlotPainter extends CustomPainter {
  /// Test-only handle on the shared intersection-marker paint. Exposed so
  /// allocation guards can prove the paint path reuses one instance instead
  /// of constructing a `Paint`/`Color` on every frame.
  @visibleForTesting
  static Paint get debugIntersectionMarkerPaint => _intersectionMarkerPaint;

  /// Test-only paint tap — see `ChromePlotPainter.debugOnPaint`.
  @visibleForTesting
  static void Function()? debugOnPaint;

  /// Test-only per-series paint tap used by layered repaint tests.
  @visibleForTesting
  static void Function(int? seriesIndex)? debugOnPaintSeries;

  /// Sampled curves and annotation data to render.
  final PlotFrame frame;

  /// Fully resolved style + interaction configuration.
  final ResolvedConfig config;

  /// Current viewport for the axes / grid.
  final PanZoom panZoom;

  /// Optional separate viewport used when plotting series on a
  /// different axis frame. Falls back to [panZoom] when null.
  final PanZoom? seriesViewport;

  /// Optional pre-built render context matching [seriesViewport].
  final PlotRenderContext? seriesCtx;

  /// The series that stand out. When there are any, the others are dimmed by
  /// [nonSelectedAlpha].
  final List<PlotSeries> selectedSeries;

  /// Alpha multiplier applied to series that are not among
  /// [selectedSeries], in `[0, 1]`.
  final double nonSelectedAlpha;

  /// Pre-built render context for [panZoom] / [size]; when
  /// omitted, the painter builds one during paint.
  final PlotRenderContext? ctx;

  /// Optional ordinal of the series represented by this painter. Interactive
  /// plots set this when each series owns a separate repaint boundary.
  final int? seriesIndex;

  /// Total series count used to resolve palette colors for a single-series
  /// frame when [seriesIndex] is set.
  final int? seriesCount;

  /// Which series to draw. The frame-level effects belong to the front.
  final PaintPass pass;

  /// Creates a painter for the series, crossing points and annotations.
  StaticPlotPainter({
    required this.frame,
    required this.config,
    this.panZoom = const PanZoom(),
    this.seriesViewport,
    this.seriesCtx,
    this.selectedSeries = const [],
    this.nonSelectedAlpha = 1.0,
    this.ctx,
    this.seriesIndex,
    this.seriesCount,
    this.pass = PaintPass.all,
  });

  @override
  void paint(Canvas canvas, Size size) {
    debugOnPaint?.call();
    debugOnPaintSeries?.call(seriesIndex);
    _guardPaint(canvas, 'static plot', () => _doPaint(canvas, size));
  }

  void _doPaint(Canvas canvas, Size size) {
    final renderCtx = ctx ?? PlotRenderContext(config, panZoom, size);
    final sCtx = seriesCtx ?? renderCtx;

    // Chrome (background / grid / axes / labels / title) lives in
    // [ChromePlotPainter], composited underneath this painter in its own
    // RepaintBoundary. Parameter-only animation frames skip that layer
    // entirely; this painter only redraws sampled data.

    canvas.save();
    canvas.clipRect(renderCtx.dataRect);

    // Series and intersections are projected from the deferred series
    // context, so they must be drawn under the corrective transform.
    // Annotations are projected from the live render context and must
    // sit outside it, or they drift/scale during a deferred pan.
    canvas.save();
    _applySeriesTransform(canvas, renderCtx, sCtx);

    final colors = config.resolveSeriesColors(
      seriesCount ?? frame.series.length,
    );
    final firstSeries = seriesIndex ?? 0;
    final lastSeries = seriesIndex == null
        ? frame.series.length
        : firstSeries + 1;
    for (int i = firstSeries; i < lastSeries && i < frame.series.length; i++) {
      final sampled = frame.series[i];
      final source = sampled.source;
      // A hidden series keeps its slot (so the others keep their colours)
      // but paints nothing.
      if (!source.visible) continue;
      if (pass != PaintPass.all &&
          config.renderers.isBackdrop(sampled) != (pass == PaintPass.ground)) {
        continue;
      }
      final colorIndex = (seriesIndex ?? i) % colors.length;
      var color = source.style?.color ?? colors[colorIndex];
      if (selectedSeries.isNotEmpty &&
          !selectedSeries.any(source.sameSeriesAs)) {
        color = color.withValues(alpha: color.a * nonSelectedAlpha);
      }
      final renderer = PlotPainterUtils.rendererForSample(
        sampled,
        config: config,
      );
      if (renderer == null) continue;
      // A series that fails, for instance in a host's own renderer, must not
      // take the others down with it.
      _guardPaint(
        canvas,
        source.label ?? '${source.runtimeType}',
        () => renderer.render(canvas, sCtx, sampled, color),
      );
    }

    // Intersections and annotations are frame-level effects. A painter with
    // [seriesIndex] owns only one sampled series; drawing effects there would
    // duplicate them once per series. The layered widget paints these above
    // the series in [StaticPlotEffectsPainter].
    final drawsEffects = seriesIndex == null && pass != PaintPass.ground;
    if (drawsEffects) {
      StaticPlotPainter.drawIntersections(canvas, frame, sCtx);
    }
    canvas.restore(); // end series transform

    if (drawsEffects && config.annotations.isNotEmpty) {
      AnnotationRenderer.drawAnnotations(canvas, renderCtx);
    }

    canvas.restore(); // end data-rect clip
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    if (oldDelegate is StaticPlotPainter) {
      if (oldDelegate.config != config) return true;
      if (oldDelegate.panZoom != panZoom) return true;
      if (oldDelegate.seriesViewport != seriesViewport) return true;
      if (oldDelegate.seriesCtx != seriesCtx) return true;
      if (!listEquals(oldDelegate.selectedSeries, selectedSeries)) return true;
      if (oldDelegate.nonSelectedAlpha != nonSelectedAlpha) return true;
      if (oldDelegate.ctx != ctx) return true;
      if (oldDelegate.seriesIndex != seriesIndex) return true;
      if (oldDelegate.seriesCount != seriesCount) return true;
      if (oldDelegate.pass != pass) return true;
      if (seriesIndex != null) {
        if (seriesIndex! >= oldDelegate.frame.series.length ||
            seriesIndex! >= frame.series.length) {
          return true;
        }
        return !identical(
          oldDelegate.frame.series[seriesIndex!],
          frame.series[seriesIndex!],
        );
      }
      return oldDelegate.frame != frame;
    }
    return true;
  }

  /// Render markers at every x where two visible curves
  /// cross. Iterates the (small) cross-product of [SampledCurveSeries]
  /// once per paint, runs the shared [sampleIntersections] root-finder per
  /// pair, and draws a small filled circle at each crossing. The pair is
  /// skipped when either curve opted out via
  /// [SeriesStyle.showIntersections] or when they live on different
  /// y-axes (no shared canvas frame to intersect in).
  static void drawIntersections(
    Canvas canvas,
    PlotFrame frame,
    PlotRenderContext sCtx,
  ) {
    final curves = <(PlotSeries, SampledCurve, YAxisSide)>[];
    for (final s in frame.series) {
      if (s is! SampledCurveSeries || !s.source.visible) continue;
      final style = s.source.style;
      if (style == null || !style.showIntersections) continue;
      // Only curves on the same Y axis share a frame to cross in.
      curves.add((s.source, s.curve, s.source.yAxis));
    }
    if (curves.length < 2) return;

    // Reused across frames: constructing a Paint (and a new Color) inside
    // the paint path is pure per-frame garbage on an interactive plot.
    final paint = _intersectionMarkerPaint;

    final xMin = sCtx.xRange.min;
    final xMax = sCtx.xRange.max;

    for (int i = 0; i < curves.length; i++) {
      for (int j = i + 1; j < curves.length; j++) {
        final (_, a, aAxis) = curves[i];
        final (_, b, bAxis) = curves[j];
        if (aAxis != bAxis) continue;
        final hits = sampleIntersections(a, b, xMin: xMin, xMax: xMax);
        for (final hit in hits) {
          if (!hit.valid) continue;
          final cx = sCtx.mapX(hit.x);
          final cy = sCtx.mapYForAxis(hit.y, aAxis);
          canvas.drawCircle(Offset(cx, cy), 4.0, paint);
        }
      }
    }
  }
}
