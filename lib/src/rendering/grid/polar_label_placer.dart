import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../axes/label_box.dart';
import '../../l10n/plot_localizations.dart';
import '../../core/enums.dart';
import '../../core/plot_number_formatter.dart';

/// Labels closer together than this, in degrees, are not drawn: there would be
/// thousands of them.
const double _minStep = 0.5;

/// The space between a label and the edge of the plot.
const double _edgeInset = 3;

/// How far inside its ring a label sits, as the factor between the two radii.
const double _ringInset = 1.05;

/// Measures label text for [PolarLabelPlacer]; injected so tests can use a
/// deterministic stub and the renderer can use [LabelLayoutCache].
typedef PolarTextMeasurer = Size Function(String text, TextStyle style);

/// Result of placing polar angle labels.
class PolarLabelLayout {
  /// Creates a layout result.
  const PolarLabelLayout({
    required this.labels,
    required this.chosenRing,
    required this.degreeStep,
  });

  /// Accepted label boxes.
  final List<LabelBox> labels;

  /// World radius of the ring the labels were placed on.
  final double chosenRing;

  /// Angular step used, in degrees.
  final double degreeStep;
}

/// Places the angle labels of a polar grid just inside the outermost ring on
/// which most of them fit, and never one over another.
class PolarLabelPlacer {
  /// Creates a placer; see [PolarGrid.angleLabelStep] and
  /// [PolarGrid.stickyAngleLabels].
  const PolarLabelPlacer({
    this.step,
    this.sticky = false,
    this.localizations = const PlotLocalizations(),
  });

  /// The angle between two labels in degrees, or null to fit them to the space.
  final double? step;

  /// Whether a label out of view moves along its ray to the edge.
  final bool sticky;

  /// How to write numbers.
  final PlotLocalizations localizations;

  /// Formats an angle in radians as a reduced π fraction.
  static String formatRadians(double degrees, int rayCount) {
    final normalized = ((degrees % 360) + 360) % 360;
    // Spokes can sit on fractions of a degree: 16 of them are 22.5° apart.
    // Count in the smallest unit that makes the angle whole.
    var scale = 1;
    while (scale < 64 &&
        (normalized * scale - (normalized * scale).round()).abs() > 1e-6) {
      scale++;
    }
    final whole = (normalized * scale).round();
    if (whole == 0) return '0';
    final gcd = _gcd(whole, 180 * scale);
    final n = whole ~/ gcd;
    final d = 180 * scale ~/ gcd;
    if (d == 1) return n == 1 ? 'π' : '${n.toString()}π';
    return n == 1 ? 'π/$d' : '${n.toString()}π/$d';
  }

  static int _gcd(int a, int b) {
    var x = a.abs();
    var y = b.abs();
    while (y != 0) {
      final t = y;
      y = x % y;
      x = t;
    }
    return math.max(1, x);
  }

  /// Places labels for the visible rings.
  PolarLabelLayout place({
    required Offset center,
    required double pixelsPerUnit,
    required double smallestRadius,
    required double largestRadius,
    required double radialStep,
    required int rayCount,
    required Rect dataRect,
    required double fontSize,
    required AngleUnit angleUnit,
    required PolarTextMeasurer measure,
  }) {
    const noLabels = PolarLabelLayout(
      labels: <LabelBox>[],
      chosenRing: 0,
      degreeStep: 0,
    );
    if (pixelsPerUnit <= 0 ||
        !pixelsPerUnit.isFinite ||
        radialStep <= 0 ||
        !radialStep.isFinite ||
        largestRadius <= 0 ||
        !largestRadius.isFinite ||
        !smallestRadius.isFinite ||
        !center.dx.isFinite ||
        !center.dy.isFinite ||
        !dataRect.left.isFinite ||
        !dataRect.right.isFinite ||
        !dataRect.top.isFinite ||
        !dataRect.bottom.isFinite ||
        rayCount <= 0) {
      return noLabels;
    }

    var degreeStep = step ?? 30;
    if (!(degreeStep >= _minStep)) return noLabels;

    final textStyle = TextStyle(fontSize: fontSize);
    var candidates = _buildCandidates(
      degreeStep: degreeStep,
      angleUnit: angleUnit,
      rayCount: rayCount,
      textStyle: textStyle,
      measure: measure,
      dataRect: dataRect,
      center: center,
    );

    final ring = _chooseRing(
      smallestRadius: smallestRadius,
      largestRadius: largestRadius,
      radialStep: radialStep,
      pixelsPerUnit: pixelsPerUnit,
      candidates: candidates,
      center: center,
      dataRect: dataRect,
    );
    if (ring <= 0) return noLabels;

    final labelDistance = ring / _ringInset * pixelsPerUnit;
    if (step == null && !sticky) {
      final arc30 = labelDistance * math.pi / 6;
      final denser = arc30 >= 780
          ? 5.0
          : arc30 >= 260
          ? 15.0
          : 30.0;
      if (denser != degreeStep) {
        degreeStep = denser;
        candidates = _buildCandidates(
          degreeStep: degreeStep,
          angleUnit: angleUnit,
          rayCount: rayCount,
          textStyle: textStyle,
          measure: measure,
          dataRect: dataRect,
          center: center,
        );
      }
    }

    final taken = TakenAreas();
    final accepted = <LabelBox>[];

    for (final c in candidates) {
      final minX = c.minX;
      final maxX = c.maxX;
      final minY = c.minY;
      final maxY = c.maxY;
      final ox = c.ox;
      final oy = c.oy;
      final dx = c.dx;
      final dy = c.dy;

      var x = ox + labelDistance * dx;
      var y = oy + labelDistance * dy;

      final inside = x >= minX && x <= maxX && y >= minY && y <= maxY;
      if (!inside) {
        if (!sticky) continue;
        // Slab ray-rect intersection keeps sticky edge labels aligned with
        // their true radial ray rather than piling up via independent clamps.
        final double txMin;
        final double txMax;
        if (dx.abs() < 1e-12) {
          if (ox < minX || ox > maxX) continue;
          txMin = -double.infinity;
          txMax = double.infinity;
        } else {
          final invDx = 1.0 / dx;
          final t1 = (minX - ox) * invDx;
          final t2 = (maxX - ox) * invDx;
          txMin = math.min(t1, t2);
          txMax = math.max(t1, t2);
        }
        final double tyMin;
        final double tyMax;
        if (dy.abs() < 1e-12) {
          if (oy < minY || oy > maxY) continue;
          tyMin = -double.infinity;
          tyMax = double.infinity;
        } else {
          final invDy = 1.0 / dy;
          final t1 = (minY - oy) * invDy;
          final t2 = (maxY - oy) * invDy;
          tyMin = math.min(t1, t2);
          tyMax = math.max(t1, t2);
        }
        final tEnter = math.max(txMin, tyMin);
        final tExit = math.min(txMax, tyMax);
        if (tExit < tEnter || tExit <= 0) continue;
        final tMin = math.max(0.0, tEnter);
        if (tMin > tExit) continue;
        final tClamped = labelDistance.clamp(tMin, tExit);
        x = (ox + tClamped * dx).clamp(minX, maxX);
        y = (oy + tClamped * dy).clamp(minY, maxY);
      }

      final bounds = Rect.fromLTWH(
        x - c.halfWidth,
        y - c.halfHeight,
        c.width,
        c.height,
      );
      if (bounds.left < dataRect.left ||
          bounds.top < dataRect.top ||
          bounds.right > dataRect.right ||
          bounds.bottom > dataRect.bottom) {
        continue;
      }
      final haloRect = bounds.inflate(3);
      if (taken.addIfFree(haloRect)) {
        accepted.add(
          LabelBox(text: c.text, bounds: bounds, anchor: Offset(x, y)),
        );
      }
    }
    return PolarLabelLayout(
      labels: accepted,
      chosenRing: ring,
      degreeStep: degreeStep,
    );
  }

  List<_PolarCandidate> _buildCandidates({
    required double degreeStep,
    required AngleUnit angleUnit,
    required int rayCount,
    required TextStyle textStyle,
    required PolarTextMeasurer measure,
    required Rect dataRect,
    required Offset center,
  }) {
    final candidates = <_PolarCandidate>[];
    for (var degrees = 0.0; degrees < 360; degrees += degreeStep) {
      final text = localizations.localizeNumber(switch (angleUnit) {
        AngleUnit.radians => formatRadians(degrees, rayCount),
        AngleUnit.degrees => '${degrees.round()}\u00B0',
        AngleUnit.degreesMinutesSeconds => PlotNumberFormatter.formatDms(
          degrees,
        ),
      });
      final size = measure(text, textStyle);
      final halfWidth = size.width / 2;
      final halfHeight = size.height / 2;
      final minX = dataRect.left + _edgeInset + halfWidth;
      final maxX = dataRect.right - _edgeInset - halfWidth;
      final minY = dataRect.top + _edgeInset + halfHeight;
      final maxY = dataRect.bottom - _edgeInset - halfHeight;
      // A label larger than the available rect cannot be clamped: Dart's
      // `clamp` throws when lower > upper. Skip it up front.
      if (minX > maxX || minY > maxY) continue;

      final mod90 = degrees % 90;
      final isCardinal = mod90.abs() < 1e-9 || (90 - mod90).abs() < 1e-9;
      final mod180 = degrees % 180;
      final isHorizontalAxis =
          mod180.abs() < 1e-9 || (180 - mod180).abs() < 1e-9;

      final angle = degrees * math.pi / 180;
      final dx = math.cos(angle);
      final dy = -math.sin(angle);

      var ox = center.dx;
      var oy = center.dy;
      if (isHorizontalAxis) {
        // Both 0 and pi sit just above the horizontal axis, clear of ticks below.
        oy -= halfHeight + 3;
      } else if (isCardinal) {
        // Both pi/2 and 3pi/2 sit just right of the vertical axis, clear of ticks left.
        ox += halfWidth + 4;
      }
      candidates.add(
        _PolarCandidate(
          text: text,
          width: size.width,
          height: size.height,
          halfWidth: halfWidth,
          halfHeight: halfHeight,
          minX: minX,
          maxX: maxX,
          minY: minY,
          maxY: maxY,
          ox: ox,
          oy: oy,
          dx: dx,
          dy: dy,
        ),
      );
    }
    return candidates;
  }

  double _chooseRing({
    required double smallestRadius,
    required double largestRadius,
    required double radialStep,
    required double pixelsPerUnit,
    required List<_PolarCandidate> candidates,
    required Offset center,
    required Rect dataRect,
  }) {
    final minIndex = (smallestRadius / radialStep).ceil();
    final maxIndex = (largestRadius / radialStep).floor();
    if (maxIndex <= 0) return 0;
    final middleIndex = ((minIndex + maxIndex) / 2).ceil().clamp(1, maxIndex);
    if (candidates.isEmpty) return 0;
    var maxHalfWidth = 0.0;
    var maxHalfHeight = 0.0;
    for (final c in candidates) {
      maxHalfWidth = math.max(maxHalfWidth, c.halfWidth);
      maxHalfHeight = math.max(maxHalfHeight, c.halfHeight);
    }

    // Smooth Desmos-style ring choice: hold at the viewport's inscribed
    // outer ring while the origin stays near screen center, then track
    // the viewport center distance smoothly as the user pans away so labels
    // walk cleanly across the center of the view.
    final usableHalfX = dataRect.width * 0.5 - _edgeInset - maxHalfWidth;
    final usableHalfY = dataRect.height * 0.5 - _edgeInset - maxHalfHeight;
    final usableHalfPx = math.min(usableHalfX, usableHalfY);
    final inscribedRing = usableHalfPx / pixelsPerUnit * _ringInset;
    final dCenterPx = (dataRect.center - center).distance;
    final centerTargetRing = dCenterPx / pixelsPerUnit * _ringInset;
    if (!inscribedRing.isFinite || !centerTargetRing.isFinite) return 0;

    final low = math.max(1, minIndex);
    if (low > maxIndex) return 0;
    final int targetIndex;
    if (centerTargetRing <= inscribedRing) {
      final floored = (inscribedRing / radialStep).floor();
      if (floored < 1) {
        return sticky ? middleIndex * radialStep : 0;
      }
      targetIndex = floored.clamp(low, maxIndex);
    } else {
      targetIndex = (centerTargetRing / radialStep).round().clamp(
        low,
        maxIndex,
      );
    }

    bool hasVisibleCandidate(int idx) {
      final ring = idx * radialStep;
      final labelDistance = ring / _ringInset * pixelsPerUnit;
      for (final c in candidates) {
        final x = c.ox + labelDistance * c.dx;
        final y = c.oy + labelDistance * c.dy;
        if (x >= c.minX && x <= c.maxX && y >= c.minY && y <= c.maxY) {
          return true;
        }
      }
      return false;
    }

    if (hasVisibleCandidate(targetIndex)) {
      return targetIndex * radialStep;
    }
    final maxDelta = math.max(targetIndex - low, maxIndex - targetIndex);
    for (var delta = 1; delta <= maxDelta; delta++) {
      final inner = targetIndex - delta;
      if (inner >= low && hasVisibleCandidate(inner)) {
        return inner * radialStep;
      }
      final outer = targetIndex + delta;
      if (outer <= maxIndex && hasVisibleCandidate(outer)) {
        return outer * radialStep;
      }
    }
    return sticky ? middleIndex * radialStep : 0;
  }
}

class _PolarCandidate {
  const _PolarCandidate({
    required this.text,
    required this.width,
    required this.height,
    required this.halfWidth,
    required this.halfHeight,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
    required this.ox,
    required this.oy,
    required this.dx,
    required this.dy,
  });

  final String text;
  final double width;
  final double height;
  final double halfWidth;
  final double halfHeight;
  final double minX;
  final double maxX;
  final double minY;
  final double maxY;
  final double ox;
  final double oy;
  final double dx;
  final double dy;
}
