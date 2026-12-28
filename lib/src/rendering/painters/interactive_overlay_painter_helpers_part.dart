// InteractiveOverlayPainter drawing helpers, extracted to keep the part file
// under the 18 KB ceiling. Part of the same library as the painter.
part of 'plot_painter.dart';

/// Drawing helpers for [InteractiveOverlayPainter]. All state is read from
/// the painter instance; these are pure structural extractions of its former
/// private instance methods.
extension InteractiveOverlayPainterHelpers on InteractiveOverlayPainter {
  void _drawPoiHighlightsAndLabels(
    Canvas canvas,
    PlotRenderContext renderCtx,
    Size size,
    List<Color> colors,
  ) {
    final visibility = config.interaction.poiVisibility;
    if (visibility == PoiVisibility.none) return;

    final isDark = config.theme.backgroundColor.computeLuminance() < 0.5;
    final bgThemeColor = config.theme.legend.backgroundColor;
    final borderThemeColor = config.theme.legend.borderColor;

    final labelColor =
        config.theme.coordinateReadout.labelStyle?.color ??
        (isDark ? NeutralPalette.shade400 : NeutralPalette.shade500);
    final valueColor =
        config.theme.coordinateReadout.valueStyle?.color ??
        (isDark ? NeutralPalette.shade50 : NeutralPalette.shade950);

    // Collect unique POIs to highlight/draw.
    final poisToDraw = <PoiHit>{};
    if (hoveredPoi != null) {
      poisToDraw.add(hoveredPoi!);
    }
    for (final p in pinnedPois) {
      poisToDraw.add(p);
    }

    // Loop 1: Draw all the highlighted active POI dots (glow, solid center, gap).
    // This ensures all dots sit underneath any tooltip labels.
    for (final hit in poisToDraw) {
      final point = hit.point;
      if (!point.valid || point.poiKind == null) continue;

      final cx = renderCtx.mapX(point.x);
      final cy = renderCtx.mapYForAxis(point.y, hit.series.yAxis);

      final dataRect = renderCtx.dataRect;
      if (cx < dataRect.left ||
          cx > dataRect.right ||
          cy < dataRect.top ||
          cy > dataRect.bottom) {
        continue;
      }

      int idx = -1;
      if (frame != null) {
        idx = frame!.series.indexWhere((s) => identical(s.source, hit.series));
      }
      final Color seriesColor = (idx != -1 && idx < colors.length)
          ? (hit.series.style?.color ?? colors[idx])
          : Colors.grey;

      final glowPaint = _glowPaint..color = seriesColor.withValues(alpha: 0.25);
      canvas.drawCircle(Offset(cx, cy), 8.0, glowPaint);

      final dotPaint = _dotPaint..color = seriesColor;
      canvas.drawCircle(Offset(cx, cy), 4.5, dotPaint);

      final gapPaint = _gapPaint
        ..strokeWidth = 1.5
        ..color = config.theme.backgroundColor;
      canvas.drawCircle(Offset(cx, cy), 4.5, gapPaint);
    }

    // Helper to draw a single tooltip label.
    void drawLabel(PoiHit hit) {
      final point = hit.point;
      if (!point.valid || point.poiKind == null) return;

      final cx = renderCtx.mapX(point.x);
      final cy = renderCtx.mapYForAxis(point.y, hit.series.yAxis);

      final dataRect = renderCtx.dataRect;
      if (cx < dataRect.left ||
          cx > dataRect.right ||
          cy < dataRect.top ||
          cy > dataRect.bottom) {
        return;
      }

      final words = config.localizations;
      final kindLabel = words.poiKindLabel(point.poiKind!);
      final direction = textDirectionOf(kindLabel);
      // The numbers and the formula keep their own direction.
      String line(String text) =>
          direction == TextDirection.ltr ? text : isolateDirection(text);
      final coordinateText = line(
        renderCtx.formatPoint(point.x, point.y, side: hit.series.yAxis),
      );
      final seriesLabel = hit.series.label;

      final List<TextSpan> spans = [
        TextSpan(
          text: '$kindLabel\n',
          style: config.textStyle(
            fontWeight: FontWeight.bold,
            fontSize: 10,
            color: labelColor,
          ),
        ),
        TextSpan(
          text: coordinateText,
          style: config.textStyle(
            style: PlotConstants.steadyDigits,
            fontWeight: FontWeight.w600,
            color: valueColor,
          ),
        ),
      ];

      if (seriesLabel != null && seriesLabel.isNotEmpty) {
        spans.add(
          TextSpan(
            text: '\n${line(words.poiSeriesLine(seriesLabel))}',
            style: config.textStyle(fontSize: 9, color: labelColor),
          ),
        );
      }

      final textSpan = TextSpan(children: spans);
      final tp = TextPainter(text: textSpan, textDirection: direction)
        ..layout();

      const double tooltipPadding = 8.0;
      final tooltipWidth = tp.width + tooltipPadding * 2;
      final tooltipHeight = tp.height + tooltipPadding * 2;

      double tx = cx + 8;
      double ty = cy - tooltipHeight - 6;

      if (tx + tooltipWidth > dataRect.right) {
        tx = cx - tooltipWidth - 8;
      }
      if (ty < dataRect.top) {
        ty = cy + 12;
      }

      tx = clampTooltip(tx, dataRect.left, dataRect.right, tooltipWidth);
      ty = clampTooltip(ty, dataRect.top, dataRect.bottom, tooltipHeight);

      final tooltipRect = Rect.fromLTWH(tx, ty, tooltipWidth, tooltipHeight);
      final rrect = RRect.fromRectAndRadius(
        tooltipRect,
        const Radius.circular(6.0),
      );

      canvas.drawShadow(
        PaintCache.instance.path('overlay.shadow', Path.new)
          ..reset()
          ..addRRect(rrect),
        isDark ? Colors.black : Colors.black.withValues(alpha: 0.15),
        3.0,
        true,
      );

      final bgPaint = PaintCache.instance.get('overlay.tooltip.bg', Paint.new)
        ..style = PaintingStyle.fill
        ..color = bgThemeColor.withValues(alpha: 0.9);
      canvas.drawRRect(rrect, bgPaint);

      final borderPaint =
          PaintCache.instance.get('overlay.tooltip.border', Paint.new)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0
            ..color = borderThemeColor;
      canvas.drawRRect(rrect, borderPaint);

      tp.paint(canvas, Offset(tx + tooltipPadding, ty + tooltipPadding));
    }

    // Loop 2: Draw all labels.
    // 2a. Draw persistent clicked POI labels first.
    for (final hit in pinnedPois) {
      // PoiHit value equality survives resampling: the hovered POI and
      // the pinned one may hold different SampledPoint instances for the
      // same world point, so compare the hits, not the point identities.
      if (hoveredPoi != null && hit == hoveredPoi) {
        continue; // skip the hovered one, we'll draw it on top
      }
      drawLabel(hit);
    }
    // 2b. Draw the hovered POI label last so it is on top of everything.
    if (hoveredPoi != null) {
      drawLabel(hoveredPoi!);
    }
  }

  void _drawCoordinatePopupTooltip(
    Canvas canvas,
    Offset position,
    double mathX,
    double mathY,
    YAxisSide side,
    PlotRenderContext renderCtx,
  ) {
    final isDark = config.theme.backgroundColor.computeLuminance() < 0.5;
    final bgThemeColor = config.theme.legend.backgroundColor;
    final borderThemeColor = config.theme.legend.borderColor;
    final valueColor =
        config.theme.coordinateReadout.valueStyle?.color ??
        (isDark ? NeutralPalette.shade50 : NeutralPalette.shade950);

    final coordinateText = renderCtx.formatPoint(mathX, mathY, side: side);

    final tp = TextPainter(
      text: TextSpan(
        text: coordinateText,
        style: config.textStyle(
          style: PlotConstants.steadyDigits,
          fontWeight: FontWeight.w600,
          color: valueColor,
        ),
      ),
      textDirection: textDirectionOf(coordinateText),
    )..layout();

    const double tooltipPadding = 8.0;
    final tooltipWidth = tp.width + tooltipPadding * 2;
    final tooltipHeight = tp.height + tooltipPadding * 2;

    final cx = position.dx;
    final cy = position.dy;
    final dataRect = renderCtx.dataRect;

    double tx = cx + 8;
    double ty = cy - tooltipHeight - 6;

    if (tx + tooltipWidth > dataRect.right) {
      tx = cx - tooltipWidth - 8;
    }
    if (ty < dataRect.top) {
      ty = cy + 12;
    }

    tx = clampTooltip(tx, dataRect.left, dataRect.right, tooltipWidth);
    ty = clampTooltip(ty, dataRect.top, dataRect.bottom, tooltipHeight);

    final tooltipRect = Rect.fromLTWH(tx, ty, tooltipWidth, tooltipHeight);
    final rrect = RRect.fromRectAndRadius(
      tooltipRect,
      const Radius.circular(6.0),
    );

    // Draw Shadow
    canvas.drawShadow(
      PaintCache.instance.path('overlay.shadow', Path.new)
        ..reset()
        ..addRRect(rrect),
      isDark ? Colors.black : Colors.black.withValues(alpha: 0.15),
      3.0,
      true,
    );

    // Draw Background
    final bgPaint = PaintCache.instance.get('overlay.tooltip.bg', Paint.new)
      ..style = PaintingStyle.fill
      ..color = bgThemeColor.withValues(alpha: 0.9);
    canvas.drawRRect(rrect, bgPaint);

    // Draw Border
    final borderPaint =
        PaintCache.instance.get('overlay.tooltip.border', Paint.new)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = borderThemeColor;
    canvas.drawRRect(rrect, borderPaint);

    tp.paint(canvas, Offset(tx + tooltipPadding, ty + tooltipPadding));
  }

  /// Draw a tangent line at the snap point. Looks
  /// up the [SampledCurve] for the snap-hit series in [frame],
  /// reads the central-difference slope via
  /// [SampledCurve.derivativeAt], projects the (dx, dy) world
  /// vector into canvas space, and strokes a line in both
  /// directions for a fixed pixel length (clipped to the data
  /// rect so it never bleeds past the plot border).
  void _drawTangent(
    Canvas canvas,
    SnapResult snap,
    PlotFrame? frame,
    PlotRenderContext ctx,
  ) {
    if (frame == null) return;
    // Tangents are function-curve math (`y = f(x)`). On
    // parametric/polar curves x is not an independent variable, so a
    // secant there is meaningless — probe point only, no tangent line.
    if (snap.series is! FunctionSeries) return;
    // Find the SampledCurve that matches the snap-hit series.
    SampledCurve? curve;
    for (final s in frame.series) {
      if (s is SampledCurveSeries && identical(s.source, snap.series)) {
        curve = s.curve;
        break;
      }
    }
    if (curve == null) return;
    final slope = curve.derivativeAt(snap.x);
    if (slope == null) return;
    final dxWorld = slope.dx;
    final dyWorld = slope.dy;
    if (!dxWorld.isFinite || !dyWorld.isFinite) return;
    // A near-zero (but nonzero) dx still divides below into an enormous
    // probeY whose canvas mapping is NaN — bail on the magnitude, not
    // just on exact zero.
    if (dxWorld.abs() < 1e-12) return;

    // Project the unit-slope vector into canvas pixels. We
    // sample two nearby world points and divide the pixel
    // delta by the world delta — this matches the canvas
    // transform (which can be log/aspect-locked) without
    // re-deriving the projection matrix.
    final px0 = ctx.mapX(snap.x);
    // Project the snap point through the snap-hit series' own
    // y-axis (right-axis series render the tangent along the wrong
    // axis when this is hardcoded to left).
    final py0 = ctx.mapYForAxis(snap.y, snap.series.yAxis);
    // probeX is one world unit in the +x direction; if the
    // world dx is essentially zero (vertical curve) bail
    // rather than divide by ~0. The derivativeAt call above
    // already returns null for that case, so the !finite
    // check below is just defensive.
    final probeX = snap.x + 1.0;
    final probeY = snap.y + (dyWorld / dxWorld);
    final px1 = ctx.mapX(probeX);
    final py1 = ctx.mapYForAxis(probeY, snap.series.yAxis);
    final dirX = px1 - px0;
    final dirY = py1 - py0;
    final len = math.sqrt(dirX * dirX + dirY * dirY);
    // NaN == 0 is false, so an exact-zero check alone lets NaN/Inf
    // lengths through into a NaN line.
    if (!len.isFinite || len < 1e-9) return;
    // Fixed tangent length on each side; clipped below to the data rect.
    const tangentPx = 60.0;
    final ux = dirX / len * tangentPx;
    final uy = dirY / len * tangentPx;
    final a = Offset(px0 - ux, py0 - uy);
    final b = Offset(px0 + ux, py0 + uy);
    final clipped = _clipToDataRect(a, b, ctx.dataRect);
    if (clipped == null) return;

    final paint = PaintCache.instance.get('overlay.tangent', Paint.new)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.grey.withAlpha(153);
    canvas.drawLine(clipped.$1, clipped.$2, paint);
  }

  /// Clamp a 60px tangent line to the data rect. A
  /// full Liang-Barsky segment clipper is overkill for a line
  /// that never leaves the rect by more than 60px; we instead
  /// fast-path the "both endpoints inside" case and otherwise
  /// clamp each endpoint to the rect bounds. The resulting
  /// line may be a few pixels shorter than 120px when the
  /// snap point is near a rect edge, which is the right
  /// visual — a tangent that bled past the plot border would
  /// be clipped by the canvas clipRect anyway.
  (Offset, Offset)? _clipToDataRect(Offset a, Offset b, Rect rect) {
    if (rect.contains(a) && rect.contains(b)) return (a, b);
    Offset snap(Offset p) => Offset(
      p.dx.clamp(rect.left, rect.right).toDouble(),
      p.dy.clamp(rect.top, rect.bottom).toDouble(),
    );
    return (snap(a), snap(b));
  }
}
