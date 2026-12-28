// SampledCurve path-building and hit-testing helpers, extracted to keep the
// part file under the 18 KB ceiling. Part of the same library.
part of 'sampled_curve.dart';

Path _sampledCurveBuildDashedPath(
  SampledCurve curve,
  PlotProjection ctx,
  YAxisSide yAxis,
  List<double> dashPattern, {
  double phase = 0,
}) {
  final points = curve.points;
  final segmentStarts = curve.segmentStarts;
  final safeScale = _dashScale(ctx.zoom);
  final filtered = dashPattern
      .where((distance) => distance > 0)
      .map((distance) => distance * safeScale)
      .toList();
  if (filtered.isEmpty) return curve.buildPath(ctx, yAxis);

  final positiveDashes = filtered.length.isOdd
      ? [...filtered, ...filtered]
      : filtered;

  final period = positiveDashes.fold<double>(0, (sum, value) => sum + value);
  var phaseRemaining = phase.isFinite ? phase % period : 0.0;
  if (phaseRemaining < 0) phaseRemaining += period;

  var dashIndex = 0;
  var dashOffset = 0.0;

  while (phaseRemaining > 0) {
    final dashLength = positiveDashes[dashIndex % positiveDashes.length];
    if (phaseRemaining >= dashLength) {
      phaseRemaining -= dashLength;
      dashIndex++;
    } else {
      dashOffset = phaseRemaining;
      phaseRemaining = 0;
    }
  }

  final path = Path();
  int segIdx = 0;

  double? currentX;
  double? currentY;
  bool isPenDown = false;

  for (int i = 0; i < points.length; i++) {
    final p = points[i];
    if (!p.valid) {
      currentX = null;
      currentY = null;
      isPenDown = false;
      continue;
    }
    final cx = ctx.mapX(p.x);
    final cy = yAxis == YAxisSide.right
        ? ctx.mapYForAxis(p.y, yAxis)
        : ctx.mapY(p.y);

    final isNewSegment =
        (segIdx < segmentStarts.length && segmentStarts[segIdx] == i) ||
        currentX == null;
    if (isNewSegment) {
      if (segIdx < segmentStarts.length && segmentStarts[segIdx] == i) {
        segIdx++;
      }
      currentX = cx;
      currentY = cy;
      isPenDown = false;
      continue;
    }

    final previousX = currentX;
    final previousY = currentY;
    if (previousY == null) continue;

    var remainingSeg = math.sqrt(
      (cx - previousX) * (cx - previousX) + (cy - previousY) * (cy - previousY),
    );
    if (remainingSeg == 0) {
      continue;
    }
    final dx = (cx - previousX) / remainingSeg;
    final dy = (cy - previousY) / remainingSeg;

    var startX = previousX;
    var startY = previousY;

    while (remainingSeg > 0) {
      final dashLength =
          positiveDashes[dashIndex % positiveDashes.length] - dashOffset;
      if (dashLength <= 0) {
        dashOffset = 0.0;
        dashIndex++;
        continue;
      }

      final isDrawPhase = dashIndex.isEven;

      if (dashLength > remainingSeg) {
        final nextX = startX + dx * remainingSeg;
        final nextY = startY + dy * remainingSeg;
        if (isDrawPhase) {
          if (!isPenDown) {
            path.moveTo(startX, startY);
            isPenDown = true;
          }
          path.lineTo(nextX, nextY);
        } else {
          isPenDown = false;
        }
        dashOffset += remainingSeg;
        remainingSeg = 0.0;
        startX = nextX;
        startY = nextY;
      } else {
        final nextX = startX + dx * dashLength;
        final nextY = startY + dy * dashLength;
        if (isDrawPhase) {
          if (!isPenDown) {
            path.moveTo(startX, startY);
            isPenDown = true;
          }
          path.lineTo(nextX, nextY);
        }
        isPenDown = false; // Pen goes up at the end of a draw dash
        remainingSeg -= dashLength;
        dashOffset = 0.0;
        dashIndex++;
        startX = nextX;
        startY = nextY;
      }
    }

    currentX = cx;
    currentY = cy;
  }

  return path;
}

/// Factor for dash lengths at [zoom], between 0.7 and 1.4.
///
/// Dashes grow with the curve while zooming in, so they do not crawl along it,
/// and halve their length each time they have doubled.
double _dashScale(double zoom) {
  if (!zoom.isFinite || zoom <= 0) return 1;
  final octave = math.log(zoom) / math.ln2;
  return math.pow(2.0, octave - octave.round()).toDouble();
}

double _sampledCurveDashPhaseForX(
  SampledCurve curve,
  PlotProjection ctx,
  YAxisSide yAxis,
  double anchorX,
) {
  final points = curve.points;
  final startIndex = points.indexWhere((point) => point.valid);
  if (startIndex < 0) return 0;

  var endIndex = startIndex;
  while (endIndex + 1 < points.length && points[endIndex + 1].valid) {
    endIndex++;
  }

  double cx(int i) => ctx.mapX(points[i].x);
  double cy(int i) => ctx.mapYForAxis(points[i].y, yAxis);
  double segmentLength(int from, int to) {
    final dx = cx(to) - cx(from);
    final dy = cy(to) - cy(from);
    return math.sqrt(dx * dx + dy * dy);
  }

  if (endIndex == startIndex) {
    return cx(startIndex) - ctx.mapX(anchorX);
  }

  final increasing = points[endIndex].x >= points[startIndex].x;
  var travelled = 0.0;
  for (int i = startIndex + 1; i <= endIndex; i++) {
    final previous = points[i - 1];
    final current = points[i];
    final length = segmentLength(i - 1, i);
    final containsAnchor = increasing
        ? anchorX >= previous.x && anchorX <= current.x
        : anchorX <= previous.x && anchorX >= current.x;
    if (containsAnchor) {
      final denominator = current.x - previous.x;
      final fraction = denominator == 0
          ? 0.0
          : ((anchorX - previous.x) / denominator).clamp(0.0, 1.0);
      return -(travelled + fraction * length);
    }
    travelled += length;
  }

  if (increasing
      ? anchorX < points[startIndex].x
      : anchorX > points[startIndex].x) {
    final dx = cx(startIndex + 1) - cx(startIndex);
    final dy = cy(startIndex + 1) - cy(startIndex);
    final fraction = dx == 0 ? 0.0 : (ctx.mapX(anchorX) - cx(startIndex)) / dx;
    return -(fraction * math.sqrt(dx * dx + dy * dy));
  }
  final dx = cx(endIndex) - cx(endIndex - 1);
  final dy = cy(endIndex) - cy(endIndex - 1);
  final fraction = dx == 0 ? 0.0 : (ctx.mapX(anchorX) - cx(endIndex)) / dx;
  return -(travelled + fraction * math.sqrt(dx * dx + dy * dy));
}

SampledPoint? _sampledCurveFindNearest(
  SampledCurve curve,
  Offset canvasPosition,
  PlotProjection ctx,
  YAxisSide yAxis, {
  double maxDistance = 20.0,
}) {
  final points = curve.points;
  final pois = curve.pois;
  if (points.isEmpty && pois.isEmpty) return null;

  final dx0 = canvasPosition.dx;
  final dy0 = canvasPosition.dy;

  final maxDistSq = maxDistance * maxDistance;
  final magnetDistSq = (maxDistance * 1.5) * (maxDistance * 1.5);
  SampledPoint? bestInterest;
  var bestInterestDistSq = magnetDistSq;
  for (final p in pois) {
    if (!p.valid) continue;
    final px = ctx.mapX(p.x);
    final py = ctx.mapYForAxis(p.y, yAxis);
    final dx = px - dx0;
    final dy = py - dy0;
    final d2 = dx * dx + dy * dy;
    if (d2 <= bestInterestDistSq) {
      bestInterest = p;
      bestInterestDistSq = d2;
    }
  }

  SampledPoint? best = bestInterest;
  double bestDistSq = bestInterest == null ? maxDistSq : bestInterestDistSq;

  int firstValid = -1;
  int lastValidIdx = -1;
  for (int i = 0; i < points.length; i++) {
    if (points[i].valid) {
      if (firstValid < 0) firstValid = i;
      lastValidIdx = i;
    }
  }
  var isSortedX = firstValid >= 0 && lastValidIdx > firstValid;
  if (isSortedX) {
    var previousX = ctx.mapX(points[firstValid].x);
    for (int i = firstValid + 1; i <= lastValidIdx; i++) {
      if (!points[i].valid) continue;
      final cx = ctx.mapX(points[i].x);
      if (cx < previousX) {
        isSortedX = false;
        break;
      }
      previousX = cx;
    }
  }

  if (isSortedX) {
    int left = 0;
    int right = points.length - 1;
    while (left <= right) {
      final mid = (left + right) >> 1;
      int validMid = mid;
      while (validMid <= right && !points[validMid].valid) {
        validMid++;
      }
      if (validMid > right) {
        right = mid - 1;
        continue;
      }
      final midX = ctx.mapX(points[validMid].x);
      if (midX < dx0 - maxDistance) {
        left = validMid + 1;
      } else if (midX > dx0 + maxDistance) {
        right = mid - 1;
      } else {
        for (int i = validMid; i >= 0; i--) {
          if (!points[i].valid) continue;
          final cx = ctx.mapX(points[i].x);
          if (cx < dx0 - maxDistance) break;
          final cy = ctx.mapYForAxis(points[i].y, yAxis);
          final ddx = cx - dx0;
          final ddy = cy - dy0;
          final distSq = ddx * ddx + ddy * ddy;
          if (distSq <= maxDistSq && distSq < bestDistSq) {
            bestDistSq = distSq;
            best = points[i];
          }
        }
        for (int i = validMid + 1; i < points.length; i++) {
          if (!points[i].valid) continue;
          final cx = ctx.mapX(points[i].x);
          if (cx > dx0 + maxDistance) break;
          final cy = ctx.mapYForAxis(points[i].y, yAxis);
          final ddx = cx - dx0;
          final ddy = cy - dy0;
          final distSq = ddx * ddx + ddy * ddy;
          if (distSq <= maxDistSq && distSq < bestDistSq) {
            bestDistSq = distSq;
            best = points[i];
          }
        }
        break;
      }
    }
  } else {
    for (final p in points) {
      if (!p.valid) continue;
      final cx = ctx.mapX(p.x);
      final cy = ctx.mapYForAxis(p.y, yAxis);
      final ddx = cx - dx0;
      final ddy = cy - dy0;
      final distSq = ddx * ddx + ddy * ddy;
      if (distSq <= maxDistSq && distSq < bestDistSq) {
        bestDistSq = distSq;
        best = p;
        if (distSq < 1.0) break;
      }
    }
  }

  return best;
}

SampledPoint? _sampledCurveFindPoiHit(
  SampledCurve curve,
  Offset canvasPosition,
  PlotProjection ctx,
  YAxisSide yAxis, {
  double maxRadius = 20.0,
}) {
  final pois = curve.pois;
  if (pois.isEmpty) return null;
  final maxDistSq = maxRadius * maxRadius;
  SampledPoint? best;
  double bestDistSq = maxDistSq;
  final dx0 = canvasPosition.dx;
  final dy0 = canvasPosition.dy;
  for (final p in pois) {
    if (!p.valid || p.poiKind == null) continue;
    final px = ctx.mapX(p.x);
    final py = ctx.mapYForAxis(p.y, yAxis);
    final dx = px - dx0;
    final dy = py - dy0;
    final d2 = dx * dx + dy * dy;
    if (d2 <= bestDistSq) {
      bestDistSq = d2;
      best = p;
    }
  }
  return best;
}
