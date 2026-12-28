// Polar grid and label painting. Part of the
// `grid_renderer.dart` library so shared helpers stay in scope.
part of 'grid_renderer.dart';

/// Resolves the polar radial-line count once for both the grid and the
/// label pass so an out-of-range count cannot freeze or skew either one.
int _polarRadialLineCount(PolarGrid config) =>
    config.radialLineCount.clamp(1, 72);

// ── Polar ──────────────────────────────────────────────────────────────────

void _drawPolarGrid(Canvas canvas, PlotRenderContext ctx, PolarGrid gridConf) {
  final majorPaint = PaintCache.instance.get('grid.majorPaint', Paint.new)
    ..color = _engineColor(
      ctx,
      _resolvedMajorColor(gridConf.color),
      layer: _GridLayerKind.major,
    )
    ..strokeWidth = gridConf.lineWidth
    ..style = PaintingStyle.stroke;

  final double centerX = ctx.mapX(0);
  final double centerY = ctx.mapY(0);

  final double pixelsPerUnit = polarPixelsPerUnit(ctx);
  final double visibleRadius = _polarVisibleRadius(ctx, centerX, centerY);
  if (!pixelsPerUnit.isFinite ||
      pixelsPerUnit <= 0 ||
      !visibleRadius.isFinite) {
    return;
  }
  final double maxWorldRadius = visibleRadius / pixelsPerUnit;
  final double radialSpacing = polarRadialSpacing(ctx, pixelsPerUnit);
  if (!isUsableSpacing(radialSpacing) || !maxWorldRadius.isFinite) return;
  final double minPixelRadius = _polarMinVisibleRadius(ctx, centerX, centerY);
  final dashPattern = gridConf.lineStyle.dashPattern;
  final center = Offset(centerX, centerY);

  canvas.save();
  canvas.clipRect(ctx.dataRect);

  final double minWorldRadius = minPixelRadius / pixelsPerUnit;
  // Rings every [spacing] world units that cross the plot area, leaving out
  // every [skipEvery]th one because a coarser pass draws it. Counting starts
  // at the nearest visible ring, so a view far from the origin keeps its rings.
  void drawRings(double spacing, int skipEvery, Paint paint) {
    if (!isUsableSpacing(spacing)) return;
    if (skipEvery > 1 && spacing * pixelsPerUnit < _minPixelGap) return;
    final first = (minWorldRadius / spacing).ceil();
    final last = (maxWorldRadius / spacing).floor();
    final path = Path();
    for (int i = math.max(1, first); i <= last; i++) {
      if (skipEvery > 1 && i % skipEvery == 0) continue;
      final double pixelRadius = i * spacing * pixelsPerUnit;
      if (pixelRadius < 1) continue;
      path.addPath(
        circularRingPath(center, pixelRadius, dashPattern: dashPattern),
        Offset.zero,
      );
    }
    canvas.drawPath(path, paint);
  }

  final concentricSubdivisions = _minorRings(
    gridConf,
    radialSpacing,
    pixelsPerUnit,
  );
  if (concentricSubdivisions > 1) {
    final double minorSpacing = radialSpacing / concentricSubdivisions;
    drawRings(
      minorSpacing,
      concentricSubdivisions,
      _strokePaint(
        'grid.minorPaint',
        _minorWithEngine(ctx, gridConf.color, gridConf.minorColor),
        gridConf.minorLineWidth,
      ),
    );
    if (gridConf.showSubMinor) {
      drawRings(
        minorSpacing / concentricSubdivisions,
        concentricSubdivisions,
        _strokePaint(
          'grid.subMinorPaint',
          _subMinorWithEngine(ctx, gridConf.color, gridConf.subMinorColor),
          gridConf.subMinorLineWidth,
        ),
      );
    }
  }
  drawRings(radialSpacing, 1, majorPaint);

  // Major radial lines — accumulated into a single Path to avoid allocating
  // two Offset objects per line (same pattern as cartesian grid lines).
  // Clamped: an uncapped count (or count <= 0, which divides by zero
  // below) freezes the frame or throws.
  final int count = _polarRadialLineCount(gridConf);
  final double maxPixelRadius = visibleRadius;

  final majorRadialSegments = <LineSegment>[];
  for (int i = 0; i < count; i++) {
    final double angle = (2 * math.pi / count) * i;
    majorRadialSegments.add((
      start: center,
      end: Offset(
        centerX + maxPixelRadius * math.cos(angle),
        centerY + maxPixelRadius * math.sin(angle),
      ),
    ));
  }
  canvas.drawPath(
    lineStylePath(majorRadialSegments, dashPattern, anchor: center),
    majorPaint,
  );

  // Minor radial lines
  final radialSubdivisions = _minorSpokes(gridConf);
  if (radialSubdivisions > 1) {
    final minorPaint = PaintCache.instance.get('grid.minorPaint', Paint.new)
      ..color = _minorWithEngine(ctx, gridConf.color, gridConf.minorColor)
      ..strokeWidth = gridConf.minorLineWidth
      ..style = PaintingStyle.stroke;

    final int totalCount = count * radialSubdivisions;
    final minorRadialSegments = <LineSegment>[];
    for (int i = 0; i < totalCount; i++) {
      if (i % radialSubdivisions == 0) continue;
      final double angle = (2 * math.pi / totalCount) * i;
      minorRadialSegments.add((
        start: center,
        end: Offset(
          centerX + maxPixelRadius * math.cos(angle),
          centerY + maxPixelRadius * math.sin(angle),
        ),
      ));
    }
    canvas.drawPath(
      lineStylePath(minorRadialSegments, dashPattern, anchor: center),
      minorPaint,
    );

    if (gridConf.showSubMinor) {
      final int subMinorTotalCount = totalCount * radialSubdivisions;
      final subMinorRadialSegments = <LineSegment>[];
      for (int i = 0; i < subMinorTotalCount; i++) {
        if (i % radialSubdivisions == 0) continue;
        final double angle = (2 * math.pi / subMinorTotalCount) * i;
        subMinorRadialSegments.add((
          start: center,
          end: Offset(
            centerX + maxPixelRadius * math.cos(angle),
            centerY + maxPixelRadius * math.sin(angle),
          ),
        ));
      }

      final subMinorPaint =
          PaintCache.instance.get('grid.subMinorPaint', Paint.new)
            ..color = _subMinorWithEngine(
              ctx,
              gridConf.color,
              gridConf.subMinorColor,
            )
            ..strokeWidth = gridConf.subMinorLineWidth
            ..style = PaintingStyle.stroke;
      canvas.drawPath(
        lineStylePath(subMinorRadialSegments, dashPattern, anchor: center),
        subMinorPaint,
      );
    }
  }

  canvas.restore();

  if (gridConf.showRadiusLabels) {
    _drawPolarRadiusLabels(
      canvas,
      ctx,
      centerX,
      centerY,
      radialSpacing,
      maxWorldRadius,
      pixelsPerUnit,
    );
  }

  // Polar angle labels are drawn by `drawPolarAngleLabels`, called from
  // ChromePlotPainter after the axes lines for correct z-order.
}

/// How many parts the minor rings divide the space between two rings into; 1
/// when they are off or too dense to see.
int _minorRings(PolarGrid grid, double spacing, double pixelsPerUnit) {
  if (!(grid.showMinorConcentric ?? grid.showMinor)) return 1;
  final parts =
      grid.concentricSubdivisions ??
      grid.minorSubdivisions ??
      GridSpacingCalculator.calculateMinorSubdivisions(spacing);
  return parts > 1 && spacing / parts * pixelsPerUnit >= _minPixelGap
      ? parts
      : 1;
}

/// How many parts the minor spokes divide the angle between two spokes into; 1
/// when they are off.
int _minorSpokes(PolarGrid grid) => grid.showMinorRadial ?? grid.showMinor
    ? grid.radialSubdivisions ??
          grid.minorSubdivisions ??
          (_polarRadialLineCount(grid) == 12 ? 3 : 2)
    : 1;

/// Angular step (in radians) between adjacent major radial spokes of [config].
double polarAngleStep(PolarGrid config) =>
    (2 * math.pi) / _polarRadialLineCount(config);

/// Effective pixels-per-world-unit scale used by [PolarGrid] rings and labels.
double polarPixelsPerUnit(PlotRenderContext ctx) {
  final double xPixels = ctx.mapX(1) - ctx.mapX(0);
  final double yPixels = ctx.mapY(0) - ctx.mapY(1);
  final double xAbs = xPixels.abs();
  final double yAbs = yPixels.abs();
  if (xAbs <= 0 && yAbs <= 0) return 1.0;
  if (xAbs <= 0) return yAbs;
  if (yAbs <= 0) return xAbs;
  return math.min(xAbs, yAbs);
}

double _polarVisibleRadius(
  PlotRenderContext ctx,
  double centerX,
  double centerY,
) {
  final corners = [
    ctx.dataRect.topLeft,
    ctx.dataRect.topRight,
    ctx.dataRect.bottomLeft,
    ctx.dataRect.bottomRight,
  ];
  double maxDistance = 0.0;
  for (final corner in corners) {
    final distance = (corner - Offset(centerX, centerY)).distance;
    if (distance > maxDistance) maxDistance = distance;
  }
  return maxDistance + 1.0;
}

double _polarMinVisibleRadius(
  PlotRenderContext ctx,
  double centerX,
  double centerY,
) {
  if (ctx.dataRect.contains(Offset(centerX, centerY))) return 0.0;

  final double dx = math.max(
    0.0,
    math.max(ctx.dataRect.left - centerX, centerX - ctx.dataRect.right),
  );
  final double dy = math.max(
    0.0,
    math.max(ctx.dataRect.top - centerY, centerY - ctx.dataRect.bottom),
  );
  return math.sqrt(dx * dx + dy * dy);
}

/// World-space spacing between adjacent major concentric circles on [PolarGrid].
double polarRadialSpacing(PlotRenderContext ctx, double pixelsPerUnit) {
  if (pixelsPerUnit <= 0 || pixelsPerUnit.isNaN || !pixelsPerUnit.isFinite) {
    return ctx.xGridSpacing;
  }
  return GridSpacingCalculator.calculateOptimalSpacing(
    ctx.dataRect.shortestSide / pixelsPerUnit,
    pixelLength: ctx.dataRect.shortestSide,
  );
}

void _drawPolarAngleLabels(
  Canvas canvas,
  PlotRenderContext ctx,
  PolarGrid polarGrid,
  double centerX,
  double centerY,
  double maxPixelRadius,
  double radialSpacing,
  double pixelsPerUnit,
) {
  final config = ctx.config;
  final count = _polarRadialLineCount(polarGrid);
  final tickStyle = LabelRenderer.tickLabelStyle(ctx, config.xAxis);
  final fontSize = tickStyle.fontSize!;
  final textStyle = tickStyle.copyWith(
    color: PlotConstants.applyOpacity(
      tickStyle.color ?? config.theme.axisColor,
      0.65,
    ),
  );
  final bgColor = config.theme.backgroundColor;

  final double minPixelRadius = _polarMinVisibleRadius(ctx, centerX, centerY);
  final double minWorldRadius = minPixelRadius / pixelsPerUnit;
  final double maxWorldRadius = maxPixelRadius / pixelsPerUnit;

  final layout =
      PolarLabelPlacer(
        step: polarGrid.angleLabelStep,
        sticky: polarGrid.stickyAngleLabels,
        localizations: config.localizations,
      ).place(
        center: Offset(centerX, centerY),
        pixelsPerUnit: pixelsPerUnit,
        smallestRadius: minWorldRadius,
        largestRadius: maxWorldRadius,
        radialStep: radialSpacing,
        rayCount: count,
        dataRect: ctx.dataRect,
        fontSize: fontSize,
        angleUnit: config.scale.angleUnit,
        measure: (text, style) {
          final laidOut = LabelLayoutCache.instance.acquire(text, textStyle);
          return Size(laidOut.width, laidOut.height);
        },
      );
  for (final box in layout.labels) {
    final laidOut = LabelLayoutCache.instance.acquire(box.text, textStyle);
    paintTextWithHalo(canvas, laidOut, box.bounds.topLeft, bgColor);
  }
}

void _drawPolarRadiusLabels(
  Canvas canvas,
  PlotRenderContext ctx,
  double centerX,
  double centerY,
  double radialSpacing,
  double maxWorldRadius,
  double pixelsPerUnit,
) {
  final config = ctx.config;
  final textStyle = LabelRenderer.tickLabelStyle(ctx, config.xAxis);
  final fontSize = textStyle.fontSize!;
  final textPainter = TextPainter(
    // Only numbers.
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.left,
  );

  final double labelY = (centerY + PlotConstants.labelMargin).clamp(
    ctx.dataRect.top + 2.0,
    ctx.dataRect.bottom - fontSize - 2.0,
  );

  double lastRight = double.negativeInfinity;
  final int firstRing = math.max(
    1,
    ((ctx.dataRect.left - centerX) / pixelsPerUnit / radialSpacing).floor(),
  );
  final int lastRing = (maxWorldRadius / radialSpacing).floor();
  for (int i = firstRing; i <= lastRing; i++) {
    final double r = i * radialSpacing;
    final double pixelRadius = r * pixelsPerUnit;
    final double labelX = centerX + pixelRadius + 4.0;
    if (labelX < ctx.dataRect.left || labelX > ctx.dataRect.right) continue;

    final label = config.localizations.localizeNumber(
      PlotNumberFormatter.format(r, gridSpacing: radialSpacing),
    );
    textPainter.text = TextSpan(text: label, style: textStyle);
    textPainter.layout();

    if (labelX + textPainter.width > ctx.dataRect.right - 2.0) continue;
    if (labelX < lastRight + _labelGap) continue;

    paintTextWithHalo(
      canvas,
      textPainter,
      Offset(labelX, labelY),
      config.theme.backgroundColor,
    );
    lastRight = labelX + textPainter.width;
  }
}
