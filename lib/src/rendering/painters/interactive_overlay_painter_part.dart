part of 'plot_painter.dart';

/// Paints the interactive overlay: crosshair lines, the snap
/// dot at the nearest curve point, and the selection
/// rectangle (drag-to-zoom).
///
/// Lives in its own `RepaintBoundary` so that the much
/// larger static painter does not have to be re-executed
/// when the mouse moves. [shouldRepaint] performs a
/// field-by-field comparison; in particular it guards
/// against the case where both old and new [SnapResult]s are
/// non-null but refer to the same point.
class InteractiveOverlayPainter extends CustomPainter {
  /// Test-only paint tap — see `ChromePlotPainter.debugOnPaint`.
  @visibleForTesting
  static void Function()? debugOnPaint;

  /// Fully resolved style + interaction configuration.
  final ResolvedConfig config;

  /// Current viewport for the overlay layer.
  final PanZoom panZoom;

  /// Pointer position used to anchor crosshair / snap, in
  /// canvas pixels. `null` hides the crosshair.
  final Offset? crosshairPosition;

  /// Pre-computed snap-to-curve hit at [crosshairPosition], or
  /// `null` for a free cursor.
  final SnapResult? snapResult;

  /// Drag-to-zoom selection rectangle in canvas pixels.
  final Rect? selectionRect;

  /// Pre-built render context for [panZoom] / canvas size;
  /// when omitted, the painter builds one during paint.
  final PlotRenderContext? ctx;

  /// Drag handles overlay that map parameter values to canvas
  /// positions and render filled circles on top of the plot.
  final List<DraggablePoint> draggablePoints;

  /// Current parameter values used to resolve [draggablePoints]
  /// positions from their named parameter slots.
  final PlotParameters parameters;

  /// Frame used by the tangent renderer to look up the [SampledCurve] for
  /// the snap-hit series. The tangent renderer calls
  /// `SampledCurve.derivativeAt` on this curve. Optional — when
  /// null, no tangent is drawn.
  final PlotFrame? frame;

  /// Currently hovered point-of-interest.
  final PoiHit? hoveredPoi;

  /// List of persistent/clicked points of interest.
  final List<PoiHit> pinnedPois;

  /// Whether the user is currently dragging the snap indicator.
  final bool isDraggingSnap;

  // Cached paints — mutated per use (established pattern: the pipeline
  // is single-threaded and synchronous, so no paint is ever shared
  // across frames).
  // Shared process-wide instances: a fresh painter is constructed for every
  // frame, so instance fields would still allocate six Paints per repaint.
  final Paint _dragPaint = PaintCache.instance.get('overlay.drag', Paint.new)
    ..style = PaintingStyle.fill;
  final Paint _dragBorderPaint = PaintCache.instance.get(
    'overlay.drag.border',
    Paint.new,
  )..style = PaintingStyle.stroke;
  final Paint _dragShadowPaint = PaintCache.instance.get(
    'overlay.drag.shadow',
    Paint.new,
  )..style = PaintingStyle.stroke;
  final Paint _glowPaint = PaintCache.instance.get('overlay.glow', Paint.new)
    ..style = PaintingStyle.fill;
  final Paint _dotPaint = PaintCache.instance.get('overlay.dot', Paint.new)
    ..style = PaintingStyle.fill;
  final Paint _gapPaint = PaintCache.instance.get('overlay.gap', Paint.new)
    ..style = PaintingStyle.stroke;

  /// Creates a painter that draws interactive chrome
  /// (crosshair, snap dot, tangent, selection rect, POI
  /// highlights) on top of the static plot.
  InteractiveOverlayPainter({
    required this.config,
    required this.panZoom,
    this.crosshairPosition,
    this.snapResult,
    this.selectionRect,
    this.ctx,
    this.draggablePoints = const [],
    this.parameters = PlotParameters.empty,
    this.frame,
    this.hoveredPoi,
    this.pinnedPois = const [],
    this.isDraggingSnap = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    debugOnPaint?.call();
    final renderCtx = ctx ?? PlotRenderContext(config, panZoom, size);

    // Clip to the data rect so tangents / crosshair lines that
    // reach past the plot border don't bleed into the axis / legend
    // padding. The per-endpoint clamp in `_clipToDataRect` already
    // catches the common case; this clipRect is the safety net for
    // segments where both endpoints sit at adjacent edges.
    canvas.save();
    canvas.clipRect(renderCtx.dataRect);

    // Draw draggable points
    for (final dp in draggablePoints) {
      final px = parameters.values[dp.xParam];
      final py = parameters.values[dp.yParam];
      if (px == null || py == null) continue;

      final cx = renderCtx.mapX(px);
      final cy = renderCtx.mapYForAxis(py, YAxisSide.left);

      // Simple off-screen check
      if (cx < 0 || cx > size.width || cy < 0 || cy > size.height) continue;

      final paintColor =
          dp.color ??
          config.theme.seriesColors?.firstOrNull ??
          PlotConstants.defaultColorPalette.first;
      final paint = _dragPaint..color = paintColor;
      canvas.drawCircle(Offset(cx, cy), dp.radius, paint);

      // Add border for premium look
      final borderPaint = _dragBorderPaint
        ..color = Colors.white
        ..strokeWidth = 2.0;
      canvas.drawCircle(Offset(cx, cy), dp.radius, borderPaint);

      // Shadow
      final shadowPaint = _dragShadowPaint
        ..color = Colors.black.withValues(alpha: 0.2)
        ..strokeWidth = 1.0;
      canvas.drawCircle(Offset(cx, cy), dp.radius + 1.0, shadowPaint);

      // Custom display label or fallback X-parameter name, positioned by dp.labelAnchor.
      final handleLabel = dp.label ?? dp.xParam;
      if (handleLabel.isNotEmpty) {
        final laidOut = LabelLayoutCache.instance.acquire(
          handleLabel,
          config.textStyle(color: paintColor),
        );
        final halfW = laidOut.width / 2;
        final halfH = laidOut.height / 2;
        final gap = dp.radius + 6.0;
        final labelOrigin = switch (dp.labelAnchor) {
          LabelAnchor.above => Offset(cx - halfW, cy - gap - laidOut.height),
          LabelAnchor.below => Offset(cx - halfW, cy + gap),
          LabelAnchor.left => Offset(cx - gap - laidOut.width, cy - halfH),
          LabelAnchor.right => Offset(cx + gap, cy - halfH),
        };
        paintTextWithHalo(
          canvas,
          laidOut,
          labelOrigin,
          config.theme.backgroundColor,
        );
      }
    }

    // 1. Crosshair + snap indicator + coordinate tooltip
    if (crosshairPosition != null && config.interaction.enableCrosshair) {
      Offset snappedPosition = crosshairPosition!;
      SnapResult? effectiveSnap = snapResult;
      double? snappedX;
      double? snappedY;

      if (config.interaction.enableSnapToGrid) {
        final crossing = GridPoints(renderCtx)
            .nearest(renderCtx.canvasToWorld(crosshairPosition!));
        if (crossing != null) {
          snappedX = crossing.dx;
          snappedY = crossing.dy;
          snappedPosition = renderCtx.worldToCanvas(crossing);
          effectiveSnap = null;
        }
      }

      final snap = effectiveSnap;
      if (snap != null) {
        final cx = renderCtx.mapX(snap.x);
        final cy = renderCtx.mapYForAxis(snap.y, snap.series.yAxis);

        if (isDraggingSnap) {
          // Drag/click state: Draw coordinate label and premium highlight dot
          _drawCoordinatePopupTooltip(
            canvas,
            Offset(cx, cy),
            snap.x,
            snap.y,
            snap.series.yAxis,
            renderCtx,
          );

          final f = frame;
          if (f != null) {
            final colors = config.resolveSeriesColors(f.series.length);
            int idx = f.series.indexWhere(
              (s) => identical(s.source, snap.series),
            );
            final Color seriesColor = (idx != -1 && idx < colors.length)
                ? (snap.series.style?.color ?? colors[idx])
                : Colors.grey;

            final glowPaint = _glowPaint
              ..color = seriesColor.withValues(alpha: 0.25);
            canvas.drawCircle(Offset(cx, cy), 8.0, glowPaint);

            final dotPaint = _dotPaint..color = seriesColor;
            canvas.drawCircle(Offset(cx, cy), 4.5, dotPaint);

            final gapPaint = _gapPaint
              ..strokeWidth = 1.5
              ..color = config.theme.backgroundColor;
            canvas.drawCircle(Offset(cx, cy), 4.5, gapPaint);
          }
        } else {
          // Hover state: Draw standard/basic snap indicator dot on the curve
          CrosshairRenderer.drawSnapIndicator(canvas, snap, renderCtx);
        }

        // Tangent line at the snap point.
        if (config.interaction.showTangentOnSnap) {
          _drawTangent(canvas, snap, frame, renderCtx);
        }
      } else {
        CrosshairRenderer.drawCrosshair(
          canvas,
          renderCtx,
          snappedPosition,
          config,
        );

        if (config.interaction.enableSnapToGrid &&
            snappedX != null &&
            snappedY != null) {
          CrosshairRenderer.drawCoordinateTooltip(
            canvas,
            size,
            snappedX,
            snappedY,
            snappedPosition,
            renderCtx,
          );
        }
      }
    }

    // 2. Selection rect
    if (selectionRect != null) {
      final constrained = selectionRect!.intersect(renderCtx.dataRect);
      final fillPaint = Paint()
        ..color = config.theme.selection.fillColor
        ..style = PaintingStyle.fill;
      final borderPaint = Paint()
        ..color = config.theme.selection.borderColor
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      canvas.drawRect(constrained, fillPaint);
      canvas.drawRect(constrained, borderPaint);
    }

    // 3. Highlighted active POI points and dynamic tooltips
    if (frame != null) {
      final colors = config.resolveSeriesColors(frame!.series.length);
      _drawPoiHighlightsAndLabels(canvas, renderCtx, size, colors);
    }

    // Restore the canvas state pushed above before the clipRect.
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    if (oldDelegate is InteractiveOverlayPainter) {
      return oldDelegate.config != config ||
          oldDelegate.panZoom != panZoom ||
          oldDelegate.crosshairPosition != crosshairPosition ||
          oldDelegate.snapResult != snapResult ||
          oldDelegate.selectionRect != selectionRect ||
          oldDelegate.draggablePoints != draggablePoints ||
          oldDelegate.parameters != parameters ||
          oldDelegate.ctx != ctx ||
          oldDelegate.frame != frame ||
          oldDelegate.hoveredPoi != hoveredPoi ||
          oldDelegate.pinnedPois != pinnedPois ||
          oldDelegate.isDraggingSnap != isDraggingSnap;
    }
    return true;
  }
}
