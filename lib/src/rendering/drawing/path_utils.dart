import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/enums.dart';

const _maxDashSteps = 65536;
const _minDashPeriod = 0.25;

({int index, double offset}) _advanceDashPhase(
  List<double> pattern,
  double period,
  double phase,
) {
  var remaining = phase.isFinite ? phase % period : 0.0;
  if (remaining < 0) remaining += period;
  var index = 0;
  var offset = 0.0;
  while (remaining > 0 && index < pattern.length) {
    final len = pattern[index % pattern.length];
    if (remaining >= len) {
      remaining -= len;
      index++;
    } else {
      offset = remaining;
      remaining = 0;
    }
  }
  return (index: index, offset: offset);
}

/// Converts a solid [Path] into a dashed path by walking its
/// segments and alternating draw/skip according to [dashPattern].
///
/// [dashPattern] is a list of lengths in pixels: `[draw, skip, draw, skip, ...]`.
///
/// Ignore non-positive and non-finite scaled lengths. An empty pattern,
/// period below 0.25 logical pixels, or geometry requiring more than
/// 65,536 dash steps falls back to a solid path.
///
/// With [visible], dashes that lie outside that part of the canvas are left out,
/// and only the others count towards that limit. A circle can be a million pixels
/// around when the view is deep inside it.
///
/// [scale] multiplies every dash length. Curve renderers pass the viewport
/// zoom so dash boundaries remain attached to world-space curve positions.
Path dashPath(
  Path source,
  List<double> dashPattern, {
  double phase = 0,
  double scale = 1,
  Rect? visible,
}) {
  final safeScale = scale.isFinite && scale > 0 ? scale : 1.0;
  final filtered = dashPattern
      .where((distance) => distance > 0)
      .map((distance) => distance * safeScale)
      .where((distance) => distance.isFinite && distance > 0)
      .toList();
  if (filtered.isEmpty) return source;

  // Odd-length patterns would invert draw/skip phases on every cycle
  // because `dashIndex.isEven` no longer maps to "draw" when the
  // pattern wraps. Duplicate the list to make it even, matching the
  // CSS `stroke-dasharray` / Skia convention.
  final positiveDashes = filtered.length.isOdd
      ? [...filtered, ...filtered]
      : filtered;

  // Consume the requested phase before the first metric. This lets callers
  // anchor a dashed curve to a stable world-space point instead of restarting
  // the pattern at whichever sample happens to be first in the current view.
  final period = positiveDashes.fold<double>(0, (sum, value) => sum + value);
  if (!period.isFinite || period < _minDashPeriod) return source;
  final startPhase = _advanceDashPhase(positiveDashes, period, phase);

  final metrics = source.computeMetrics();
  final dashedPath = Path();
  var dashIndex = startPhase.index;
  var dashOffset = startPhase.offset;

  var steps = 0;
  for (final metric in metrics) {
    var distance = 0.0;
    while (distance < metric.length) {
      while (visible != null && dashIndex.isEven) {
        // The path can't get back into view on less than the straight way.
        // Whole periods keep the dashes where they are.
        final at = metric.getTangentForOffset(distance)?.position;
        final away = at == null ? 0.0 : _distanceToRect(at, visible);
        final skipped = math.min(away, metric.length - distance) ~/ period;
        if (skipped == 0) break;
        distance += skipped * period;
      }
      if (++steps > _maxDashSteps) return source;
      final dashLength =
          positiveDashes[dashIndex % positiveDashes.length] - dashOffset;
      if (dashLength <= 0) {
        dashOffset = 0.0;
        dashIndex++;
        continue;
      }

      final remaining = metric.length - distance;
      if (dashLength > remaining) {
        if (dashIndex.isEven) {
          dashedPath.addPath(
            metric.extractPath(distance, metric.length),
            Offset.zero,
          );
        }
        dashOffset += remaining;
        distance = metric.length;
      } else {
        if (dashIndex.isEven) {
          dashedPath.addPath(
            metric.extractPath(distance, distance + dashLength),
            Offset.zero,
          );
        }
        final next = distance + dashLength;
        if (next <= distance) return source;
        distance = next;
        dashOffset = 0.0;
        dashIndex++;
      }
    }
  }

  return dashedPath;
}

double _distanceToRect(Offset point, Rect rect) => Offset(
  math.max(0, math.max(rect.left - point.dx, point.dx - rect.right)),
  math.max(0, math.max(rect.top - point.dy, point.dy - rect.bottom)),
).distance;

/// A straight world/canvas line segment.
typedef LineSegment = ({Offset start, Offset end});

/// Builds a dashed path from straight [segments] using arithmetic dash
/// placement.
///
/// When [anchor] is provided and finite, each segment computes its dash phase
/// from the world-origin projection along the segment direction so panning
/// translates dashes together with the lines.
Path dashedLineSegmentsPath(
  Iterable<LineSegment> segments,
  List<double> dashPattern, {
  double phase = 0,
  Offset? anchor,
}) {
  final filtered = dashPattern.where((d) => d > 0 && d.isFinite).toList();
  if (filtered.isEmpty) {
    return _solidSegmentsPath(segments);
  }
  final pattern = filtered.length.isOdd ? [...filtered, ...filtered] : filtered;
  final period = pattern.fold<double>(0, (sum, v) => sum + v);
  if (!period.isFinite || period < _minDashPeriod) {
    return _solidSegmentsPath(segments);
  }

  final useAnchor = anchor != null && anchor.dx.isFinite && anchor.dy.isFinite;
  var dashIndex = 0;
  var dashOffset = 0.0;
  if (!useAnchor) {
    final startPhase = _advanceDashPhase(pattern, period, phase);
    dashIndex = startPhase.index;
    dashOffset = startPhase.offset;
  }

  final out = Path();
  var steps = 0;
  for (final segment in segments) {
    final dx = segment.end.dx - segment.start.dx;
    final dy = segment.end.dy - segment.start.dy;
    final length = math.sqrt(dx * dx + dy * dy);
    if (!length.isFinite || length <= 0) continue;
    final ux = dx / length;
    final uy = dy / length;
    if (useAnchor) {
      final rawPhase =
          (segment.start.dx - anchor.dx) * ux +
          (segment.start.dy - anchor.dy) * uy;
      final startPhase = _advanceDashPhase(pattern, period, rawPhase);
      dashIndex = startPhase.index;
      dashOffset = startPhase.offset;
    }
    var t = 0.0;
    while (t < length) {
      if (++steps > _maxDashSteps) return _solidSegmentsPath(segments);
      final dashLen = pattern[dashIndex % pattern.length] - dashOffset;
      if (dashLen <= 0) {
        dashOffset = 0.0;
        dashIndex++;
        continue;
      }
      final step = math.min(dashLen, length - t);
      if (dashIndex.isEven) {
        out.moveTo(segment.start.dx + ux * t, segment.start.dy + uy * t);
        out.lineTo(
          segment.start.dx + ux * (t + step),
          segment.start.dy + uy * (t + step),
        );
      }
      final next = t + step;
      if (next <= t) return _solidSegmentsPath(segments);
      t = next;
      dashOffset += step;
      if (step >= dashLen) {
        dashOffset = 0.0;
        dashIndex++;
      }
    }
  }
  return out;
}

const double _kOctantAlpha = 0.26521648983954406; // 4/3 * tan(pi/16)
const double _kSqrtHalf = math.sqrt1_2;
const List<double> _kOctantUx = <double>[
  1.0,
  _kSqrtHalf,
  0.0,
  -_kSqrtHalf,
  -1.0,
  -_kSqrtHalf,
  0.0,
  _kSqrtHalf,
  1.0,
];
const List<double> _kOctantUy = <double>[
  0.0,
  _kSqrtHalf,
  1.0,
  _kSqrtHalf,
  0.0,
  -_kSqrtHalf,
  -1.0,
  -_kSqrtHalf,
  0.0,
];

/// Builds a closed 8-octant cubic Bézier ellipse matching [oval].
///
/// Using explicit cubics avoids Skia/Impeller's single-oval stroke fast path
/// (`SkPath::isOval()`), whose inner-cavity shader can invert corner regions at
/// large radii on some desktop GPU drivers, while keeping radial error below
/// `1.5e-5`. Returns an empty [Path] for non-finite or non-positive rects.
Path analyticOvalPath(Rect oval) {
  final out = Path();
  if (!oval.left.isFinite ||
      !oval.top.isFinite ||
      !oval.right.isFinite ||
      !oval.bottom.isFinite ||
      oval.width <= 0 ||
      oval.height <= 0) {
    return out;
  }
  final cx = oval.center.dx;
  final cy = oval.center.dy;
  final rx = oval.width * 0.5;
  final ry = oval.height * 0.5;
  out.moveTo(cx + rx, cy);
  for (var i = 0; i < 8; i++) {
    final ux0 = _kOctantUx[i];
    final uy0 = _kOctantUy[i];
    final ux1 = _kOctantUx[i + 1];
    final uy1 = _kOctantUy[i + 1];
    out.cubicTo(
      cx + (ux0 - _kOctantAlpha * uy0) * rx,
      cy + (uy0 + _kOctantAlpha * ux0) * ry,
      cx + (ux1 + _kOctantAlpha * uy1) * rx,
      cy + (uy1 - _kOctantAlpha * ux1) * ry,
      cx + ux1 * rx,
      cy + uy1 * ry,
    );
  }
  out.close();
  return out;
}

/// Builds a dashed circle (or solid ring when the pattern is empty) by
/// emitting `arcTo` arcs directly around the circumference.
///
/// Avoids `computeMetrics()` / `extractPath()` on an oval, which is far more
/// expensive than on straight lines and was the dominant cost for dashed
/// polar concentric grids.
Path circularRingPath(
  Offset center,
  double radius, {
  List<double>? dashPattern,
}) {
  final out = Path();
  if (radius <= 0 || !radius.isFinite) return out;
  final rect = Rect.fromCircle(center: center, radius: radius);
  if (dashPattern == null || dashPattern.isEmpty) {
    return analyticOvalPath(rect);
  }
  final filtered = dashPattern.where((d) => d > 0 && d.isFinite).toList();
  if (filtered.isEmpty) {
    return analyticOvalPath(rect);
  }
  final pattern = filtered.length.isOdd ? [...filtered, ...filtered] : filtered;
  final circumference = 2 * math.pi * radius;
  final period = pattern.fold<double>(0, (sum, v) => sum + v);
  if (!circumference.isFinite || !period.isFinite || period < _minDashPeriod) {
    return analyticOvalPath(rect);
  }

  var dashIndex = 0;
  var distance = 0.0;
  while (distance < circumference) {
    if (dashIndex >= _maxDashSteps) return analyticOvalPath(rect);
    final dashLen = pattern[dashIndex % pattern.length];
    final step = math.min(dashLen, circumference - distance);
    if (dashIndex.isEven) {
      final startAngle = distance / radius;
      final endAngle = (distance + step) / radius;
      out.moveTo(
        center.dx + radius * math.cos(startAngle),
        center.dy + radius * math.sin(startAngle),
      );
      out.arcTo(rect, startAngle, endAngle - startAngle, false);
    }
    final next = distance + step;
    if (next <= distance) return analyticOvalPath(rect);
    distance = next;
    dashIndex++;
  }
  return out;
}

Path _solidSegmentsPath(Iterable<LineSegment> segments) {
  final out = Path();
  for (final segment in segments) {
    out.moveTo(segment.start.dx, segment.start.dy);
    out.lineTo(segment.end.dx, segment.end.dy);
  }
  return out;
}

/// Builds a solid or dashed path from straight [segments] according to
/// [pattern]. A null/empty pattern yields a solid path.
Path lineStylePath(
  Iterable<LineSegment> segments,
  List<double>? pattern, {
  Offset? anchor,
}) {
  if (pattern == null || pattern.isEmpty) return _solidSegmentsPath(segments);
  return dashedLineSegmentsPath(segments, pattern, anchor: anchor);
}

/// Strokes [path] with [paint], dashed by [dashPattern] when it is not empty.
///
/// Dashes outside [visible] are left out.
void strokeWithDash(
  Canvas canvas,
  Path path,
  Paint paint,
  List<double>? dashPattern, {
  Rect? visible,
}) {
  if (dashPattern == null || dashPattern.isEmpty) {
    canvas.drawPath(path, paint);
  } else {
    drawDashes(
      canvas,
      dashPath(path, dashPattern, visible: visible?.inflate(paint.strokeWidth)),
      paint,
    );
  }
}

/// Draws [dashes], a path that consists of separate dashes, with flat ends.
///
/// Round ends reach half a line width into the gaps, which would close the
/// gaps of a fine pattern altogether.
void drawDashes(Canvas canvas, Path dashes, Paint paint) {
  final cap = paint.strokeCap;
  paint.strokeCap = StrokeCap.butt;
  canvas.drawPath(dashes, paint);
  paint.strokeCap = cap;
}

/// Resolves the default marker radius for point-style series.
///
/// An explicit [pointRadius] always wins. Otherwise the marker scales with
/// the series' own [styleLineWidth], or with [fallbackLineWidth] (the global
/// style default) when the series has none. Centralizing this keeps every
/// renderer drawing identical markers for an identical `SeriesStyle`.
double defaultPointMarkerRadius({
  double? pointRadius,
  double? styleLineWidth,
  required double fallbackLineWidth,
}) {
  if (pointRadius != null) return pointRadius;
  return (styleLineWidth ?? fallbackLineWidth) * 2.0;
}

/// Draws arrowheads at the ends of [path] according to [mode].
///
/// Delegates to the path's own metrics so it works for straight segments,
/// polylines and smooth curves alike. [length] is the arrowhead's side
/// length in logical pixels; a zero-length path draws nothing.
///
/// [color] is the already-resolved stroke color; heads are always painted
/// as one filled [Paint] (never the caller's hollow stroke paint). Callers
/// should pass the OPEN polyline so a closing chord cannot skew the
/// tangent; a closed contour gets no head.
void drawArrowheads(
  Canvas canvas,
  Path path,
  Color color,
  ArrowDirection mode, {
  double length = 10,
}) {
  if (mode == ArrowDirection.none || length <= 0) return;
  final headPaint = Paint()
    ..style = PaintingStyle.fill
    ..color = color;
  for (final metric in path.computeMetrics()) {
    final total = metric.length;
    if (total <= 0 || metric.isClosed) continue;
    if (mode == ArrowDirection.positive || mode == ArrowDirection.both) {
      final tangent = metric.getTangentForOffset(total);
      if (tangent != null) {
        _drawHead(canvas, headPaint, tangent.position, tangent.vector, length);
      }
    }
    if (mode == ArrowDirection.both) {
      final tangent = metric.getTangentForOffset(0);
      if (tangent != null) {
        _drawHead(canvas, headPaint, tangent.position, -tangent.vector, length);
      }
    }
  }
}

void _drawHead(
  Canvas canvas,
  Paint paint,
  Offset tip,
  Offset direction,
  double length,
) {
  final mag = direction.distance;
  if (mag == 0) return;
  final forward = direction / mag;
  final normal = Offset(-forward.dy, forward.dx);
  final back = tip - forward * length;
  final halfWidth = length * 0.42;
  final path = Path()
    ..moveTo(tip.dx, tip.dy)
    ..lineTo(back.dx + normal.dx * halfWidth, back.dy + normal.dy * halfWidth)
    ..lineTo(back.dx - normal.dx * halfWidth, back.dy - normal.dy * halfWidth)
    ..close();
  canvas.drawPath(path, paint);
}
