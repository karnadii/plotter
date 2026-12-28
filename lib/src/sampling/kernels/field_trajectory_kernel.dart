// Shared, engine-agnostic geometry helpers for the field sampling lanes.
//
// Heatmap / vector / slope-field sampling builds its geometry one row at a
// time. The pure row-walk, sample-assembly, magnitude-range and trajectory
// stitching math lives here so the batch async and sync variants (and the
// direct lane that delegates to them) share one implementation.

import 'dart:math' as math;

import '../../core/guards.dart';
import '../../frame/plot_frame.dart';
import '../../frame/sampled_curve.dart';

/// Shared vector-sample assembly. Finite (dx, dy) pairs become
/// magnitude-tagged samples; an Inf magnitude is rejected so the min/max pass
/// cannot produce an un-rampable color index.
List<VectorFieldSample> assembleVectorSamples(
  List<double> rowXs,
  double y,
  List<double> dxValues,
  List<double> dyValues,
) {
  final out = <VectorFieldSample>[];
  for (var k = 0; k < rowXs.length; k++) {
    final dxVal = k < dxValues.length ? dxValues[k] : double.nan;
    final dyVal = k < dyValues.length ? dyValues[k] : double.nan;
    if (dxVal.isFinite && dyVal.isFinite) {
      final mag = math.sqrt(dxVal * dxVal + dyVal * dyVal);
      if (!mag.isFinite) continue;
      out.add(VectorFieldSample(rowXs[k], y, dxVal, dyVal, mag));
    }
  }
  return out;
}

/// Finite min/max over vector magnitudes for the color ramp. Input
/// magnitudes are finite by construction ([assembleVectorSamples] filters).
({double? min, double? max}) magnitudeRange(
  Iterable<VectorFieldSample> samples,
) {
  double? min;
  double? max;
  for (final s in samples) {
    if (min == null || s.magnitude < min) min = s.magnitude;
    if (max == null || s.magnitude > max) max = s.magnitude;
  }
  return (min: min, max: max);
}

/// Shared slope-direction sample assembly. A finite dy/dx becomes a unit
/// direction arrow; non-finite slopes leave a gap.
List<SlopeFieldSample> assembleSlopeDirectionSamples(
  List<double> rowXs,
  double y,
  List<double> values,
) {
  final field = <SlopeFieldSample>[];
  for (var k = 0; k < rowXs.length; k++) {
    final dyDx = k < values.length ? values[k] : double.nan;
    if (dyDx.isFinite) {
      final mag = math.sqrt(1.0 + dyDx * dyDx);
      field.add(SlopeFieldSample(rowXs[k], y, 1.0 / mag, dyDx / mag));
    }
  }
  return field;
}

/// Stitches forward and backward RK integration legs into one [SampledCurve].
///
/// The backward leg is reversed and its shared endpoint dropped, then samples
/// outside log-representable space are invalidated and segment boundaries are
/// emitted on invalid → valid transitions (a gap is a domain boundary, not a
/// bridge).
SampledCurve stitchTrajectory({
  required List<SampledPoint> forward,
  required List<SampledPoint> backward,
  required bool logX,
  required bool logY,
}) {
  final backRev = backward.reversed.toList();
  final backTrimmed = backRev.isEmpty
      ? const <SampledPoint>[]
      : backRev.sublist(0, backRev.length - 1);
  final points = [
    for (final p in [...backTrimmed, ...forward])
      isLogRepresentable(logX: logX, logY: logY, x: p.x, y: p.y)
          ? p
          : SampledPoint(x: p.x, y: p.y, valid: false),
  ];
  final segmentStarts = <int>[];
  var lastWasInvalid = true;
  for (var i = 0; i < points.length; i++) {
    if (!points[i].valid) {
      lastWasInvalid = true;
      continue;
    }
    if (lastWasInvalid) segmentStarts.add(i);
    lastWasInvalid = false;
  }
  return SampledCurve(points, segmentStarts);
}

/// Generous blow-up bounds `[min, max]` for ODE trajectory integration.
///
/// Always encloses both the visible viewport `[yMin, yMax]` and the seed's
/// [startY] with a scale-invariant margin so trajectories starting off-screen
/// or briefly dipping outside the viewport still integrate through the
/// visible region, while runaway blow-ups terminate cleanly.
({double min, double max}) trajectoryYBounds({
  required double yMin,
  required double yMax,
  required double startY,
}) {
  final ySpan = (yMax - yMin).abs();
  final yLo = math.min(yMin, startY);
  final yHi = math.max(yMax, startY);
  final margin = math.max(ySpan * 10.0, (yHi - yLo) * 2.0);
  final pad = margin.isFinite && margin > 0 ? margin : 1.0;
  return (min: yLo - pad, max: yHi + pad);
}
