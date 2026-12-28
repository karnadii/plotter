// Dots and isometric grid painting. Part of the
// `grid_renderer.dart` library so shared helpers stay in scope.
part of 'grid_renderer.dart';

// ── Extended grid types ──────────────────────────────────────────

/// Renders [DotGrid]: filled circles at every cartesian
/// grid intersection. The dot radius comes from
/// `grid.dotRadius`; the spacing comes from the cartesian
/// `xGridSpacing` / `yGridSpacing` so a dot grid shares density
/// with a cartesian grid in the same viewport.
///
/// All dots are pushed into a single [Path] via `addOval` so the
/// whole grid is one `canvas.drawPath` call. Minor/sub-minor
/// grids are skipped — the dots are already the atomic unit.
///
/// Rows and columns come from [AxisTicks], which widens a step that is too
/// dense for the screen.
void _drawDotsGrid(Canvas canvas, PlotRenderContext ctx, DotGrid gridConf) {
  final dataRect = ctx.dataRect;
  // Invisible dots (r <= 0) still pay the layout loop below, so skip early.
  final r = gridConf.dotRadius;
  if (!r.isFinite || r <= 0) return;
  final columns = _spreadDots(AxisTicks.of(ctx, PlotAxis.x), ctx.mapX, r);
  final rows = _spreadDots(AxisTicks.of(ctx, PlotAxis.left), ctx.mapY, r);
  if (columns.isEmpty || rows.isEmpty) return;

  final dotPaint = PaintCache.instance.get('grid.dotPaint', Paint.new)
    ..color = _engineColor(
      ctx,
      _resolvedMajorColor(gridConf.color),
      layer: _GridLayerKind.major,
    )
    ..style = PaintingStyle.fill;

  final dots = Path();
  for (final y in rows) {
    final cy = ctx.mapY(y).roundToDouble();
    if (cy + r < dataRect.top || cy - r > dataRect.bottom) continue;
    for (final x in columns) {
      final cx = ctx.mapX(x).roundToDouble();
      if (cx + r < dataRect.left || cx - r > dataRect.right) continue;
      dots.addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
    }
  }
  canvas.drawPath(dots, dotPaint);
}

/// Grid values far enough apart for dots of [radius] to stay separate.
List<double> _spreadDots(
  AxisTicks ticks,
  double Function(double value) position,
  double radius,
) {
  final values = ticks.major;
  if (values.length < 2) return values;
  final pitch =
      (position(values.last) - position(values.first)).abs() /
      (values.length - 1);
  final stride = AxisTicks.strideFor(pitch, 6 * radius);
  if (stride == 1) return values;
  // Counted from zero, so panning does not make the dots jump.
  final spacing = ticks.spacing;
  return [
    for (final (i, value) in values.indexed)
      if ((spacing == null ? i : (value / spacing).round()) % stride == 0)
        value,
  ];
}

void _drawIsometricGrid(
  Canvas canvas,
  PlotRenderContext ctx,
  IsometricGrid gridConf,
) {
  final dataRect = ctx.dataRect;
  final xRange = ctx.xRange;
  final yRange = ctx.yRange;
  final steps = _isometricSpacing(ctx, gridConf);
  if (steps == null) return;

  final majorPaint = PaintCache.instance.get('grid.majorPaint', Paint.new)
    ..color = _engineColor(
      ctx,
      _resolvedMajorColor(gridConf.color),
      layer: _GridLayerKind.major,
    )
    ..strokeWidth = gridConf.lineWidth
    ..style = PaintingStyle.stroke;

  final baseAngle = _isometricAngle(gridConf);
  final angles = <double>[
    baseAngle,
    baseAngle + math.pi / 3,
    baseAngle + 2 * math.pi / 3,
  ];
  final majorSegments = <LineSegment>[];
  for (final angle in angles) {
    _addIsometricLineSet(
      majorSegments,
      ctx,
      xRange,
      yRange,
      dataRect,
      angle,
      steps.major,
    );
  }

  List<LineSegment>? minorSegments;
  Paint? minorPaint;
  if (steps.minor case final minorSpacing?) {
    minorPaint = PaintCache.instance.get('grid.minorPaint', Paint.new)
      ..color = _minorWithEngine(ctx, gridConf.color, gridConf.minorColor)
      ..strokeWidth = gridConf.minorLineWidth
      ..style = PaintingStyle.stroke;
    minorSegments = <LineSegment>[];
    for (final angle in angles) {
      _addIsometricLineSet(
        minorSegments,
        ctx,
        xRange,
        yRange,
        dataRect,
        angle,
        minorSpacing,
      );
    }
  }

  final dashPattern = gridConf.lineStyle.dashPattern;
  final dashAnchor = Offset(ctx.mapX(0), ctx.mapY(0));
  canvas.save();
  canvas.clipRect(dataRect);
  canvas.drawPath(
    lineStylePath(majorSegments, dashPattern, anchor: dashAnchor),
    majorPaint,
  );
  if (minorSegments != null && minorPaint != null) {
    canvas.drawPath(
      lineStylePath(minorSegments, dashPattern, anchor: dashAnchor),
      minorPaint,
    );
  }
  canvas.restore();
}

/// Direction of the first of the three line families of [grid].
double _isometricAngle(IsometricGrid grid) =>
    grid.angle.isFinite ? grid.angle : math.pi / 6;

/// World distance between the major lines of one direction and between the
/// minor ones, which are `null` when they are off or too dense to see. No lines
/// at all give `null`.
({double major, double? minor})? _isometricSpacing(
  PlotRenderContext ctx,
  IsometricGrid grid,
) {
  final configured = grid.spacing ?? ctx.xGridSpacing;
  if (!isUsableSpacing(configured)) return null;
  final double xPxPerUnit = (ctx.mapX(1) - ctx.mapX(0)).abs();
  final double yPxPerUnit = (ctx.mapY(0) - ctx.mapY(1)).abs();
  final double pixelsPerUnit = math.min(
    xPxPerUnit > 0 ? xPxPerUnit : double.infinity,
    yPxPerUnit > 0 ? yPxPerUnit : double.infinity,
  );
  if (!pixelsPerUnit.isFinite) return null;
  final major =
      configured *
      AxisTicks.strideFor(configured * pixelsPerUnit, AxisTicks.minMajorGap);
  final divisions = grid.showMinor
      ? grid.minorSubdivisions ??
            GridSpacingCalculator.calculateMinorSubdivisions(major)
      : 1;
  final minor = major / divisions;
  return (
    major: major,
    minor: divisions > 1 && minor * pixelsPerUnit >= _minPixelGap
        ? minor
        : null,
  );
}

/// Appends one set of parallel lines (every [spacing] world units
/// apart) at [angle] to [out]. Lines are clipped to the data
/// rect via endpoint projection so off-screen lines don't
/// pollute the path.
void _addIsometricLineSet(
  List<LineSegment> out,
  PlotRenderContext ctx,
  ViewportRange xRange,
  ViewportRange yRange,
  Rect dataRect,
  double angle,
  double spacing,
) {
  final cosA = math.cos(angle);
  final sinA = math.sin(angle);

  // Normal range that intersects the world rect — projected inline
  // from the four corners (avoids four Offset allocations per call).
  final double xMin = xRange.min;
  final double xMax = xRange.max;
  final double yMin = yRange.min;
  final double yMax = yRange.max;
  final double n00 = xMin * sinA - yMin * cosA;
  final double n01 = xMin * sinA - yMax * cosA;
  final double n10 = xMax * sinA - yMin * cosA;
  final double n11 = xMax * sinA - yMax * cosA;
  final double minNormal = math.min(math.min(n00, n01), math.min(n10, n11));
  final double maxNormal = math.max(math.max(n00, n01), math.max(n10, n11));

  final double xSpan = xMax - xMin;
  final double ySpan = yMax - yMin;
  final double extent = math.sqrt(xSpan * xSpan + ySpan * ySpan) + spacing * 2;
  final double start =
      (minNormal / spacing).floorToDouble() * spacing - spacing;
  final double end = (maxNormal / spacing).ceilToDouble() * spacing + spacing;

  // Viewport center: each line's segment is centered on the point of the
  // line closest to this center, not on its foot at world origin (the old
  // behavior). Centering at the origin foot made lines vanish from the
  // visible area when panned/zoomed far from origin.
  final double viewCx = (xMin + xMax) / 2;
  final double viewCy = (yMin + yMax) / 2;

  // Hoist dataRect bounds so the coarse clip avoids four property
  // reads per line.
  final double dLeft = dataRect.left;
  final double dRight = dataRect.right;
  final double dTop = dataRect.top;
  final double dBottom = dataRect.bottom;

  final int lineCount = gridLineCount(start, end, spacing);
  for (int i = 0; i <= lineCount; i++) {
    final double d = start + i * spacing;
    // Line is the set of points (x, y) with
    // x*sinA - y*cosA = d, parameterized by t.
    // Foot of the perpendicular from world origin to this line.
    final double fx = d * sinA;
    final double fy = -d * cosA;
    // Project the viewport center onto the line direction to find the
    // on-line point nearest the visible area.
    final double t = (viewCx - fx) * cosA + (viewCy - fy) * sinA;
    final double cx = fx + t * cosA;
    final double cy = fy + t * sinA;
    final double p1x = cx - cosA * extent;
    final double p1y = cy - sinA * extent;
    final double p2x = cx + cosA * extent;
    final double p2y = cy + sinA * extent;
    final double c1x = ctx.mapX(p1x);
    final double c1y = ctx.mapY(p1y);
    final double c2x = ctx.mapX(p2x);
    final double c2y = ctx.mapY(p2y);
    // Coarse clip: skip lines whose canvas endpoints are both
    // outside the data rect on the same axis. With the canvas-level
    // clipRect in _drawIsometricGrid this is purely an optimisation
    // — it skips path segments that would only be clipped at
    // raster time.
    if ((c1x < dLeft && c2x < dLeft) ||
        (c1x > dRight && c2x > dRight) ||
        (c1y < dTop && c2y < dTop) ||
        (c1y > dBottom && c2y > dBottom)) {
      continue;
    }
    out.add((start: Offset(c1x, c1y), end: Offset(c2x, c2y)));
  }
}
