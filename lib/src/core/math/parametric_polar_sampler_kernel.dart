// Shared, engine-agnostic math for parametric and polar sampling lanes.
//
// The batch lane owns the parametric/polar grid construction (both its async
// and sync variants), while the direct lane shares the same sample-count
// policy through [calculateSteps]. Keeping the grid helpers here makes the
// animation-stable grids one canonical implementation.

import 'dart:math' as math;

import '../constants.dart';
import 'function_sampler_kernel.dart';

/// Evenly spaced [steps] + 1 samples from [min] to [max].
///
/// [steps] is the interval count and must be positive: zero intervals would
/// divide by zero (`0 / 0` → NaN seeds the evaluator with a poison sample), so
/// non-positive counts throw [ArgumentError].
List<double> linspace(double min, double max, int steps) {
  if (steps <= 0) {
    throw ArgumentError.value(steps, 'steps', 'must be positive');
  }
  return List<double>.generate(
    steps + 1,
    (i) => min + (i / steps) * (max - min),
  );
}

/// Builds an animation-stable parameter grid anchored at [min].
///
/// Parametric draw animations commonly grow from `0` to `2*pi`; redistributing
/// a fixed number of samples over every new [max] makes all previously drawn
/// vertices move each frame. A fixed full-turn step preserves that prefix and
/// only adds new vertices plus the exact live endpoint.
List<double> interactiveParametricGrid(double min, double max, int requested) {
  final requestedCount = requested.clamp(1, PlotConstants.maxSamplingPoints);
  final fullTurnPoints = math.min(
    PlotConstants.maxSamplingPoints,
    math.max(2, requestedCount * 8),
  );
  final step = 2 * math.pi / (fullTurnPoints - 1);
  final spanQuotient = (max - min) / step;

  // Extremely long non-angular domains cannot retain the full-turn density
  // within the hard point cap. Fall back to a bounded uniform grid rather
  // than connecting a truncated prefix directly to the live endpoint. A
  // non-finite quotient (huge/opposite-signed bounds) takes the same path —
  // floor() would throw on infinity.
  if (!spanQuotient.isFinite ||
      spanQuotient + 2 > PlotConstants.maxSamplingPoints) {
    return linspace(min, max, PlotConstants.maxSamplingPoints - 1);
  }
  final completeSteps = spanQuotient.floor();

  final values = List<double>.generate(
    completeSteps + 1,
    (i) => min + i * step,
    growable: true,
  );
  final tolerance = step * 1e-9;
  if ((values.last - max).abs() <= tolerance) {
    values[values.length - 1] = max;
  } else {
    values.add(max);
  }
  return values;
}

/// Picks the sample count for a polar sweep over `[thetaMin, thetaMax]`.
///
/// Settled frames use the cycle-scaled [calculateSteps] density (the sync
/// lane's `parameterSpace: true` policy). Interactive frames stay within a
/// frame budget by capping at twice the requested count.
int polarSampleCount({
  required double thetaMin,
  required double thetaMax,
  required double canvasWidth,
  required int? sampleCount,
}) {
  final thetaRange = (thetaMax - thetaMin).abs();
  if (sampleCount == null) {
    return calculateSteps(thetaRange, canvasWidth, parameterSpace: true);
  }
  final revolutions = thetaRange / (2 * math.pi);
  final scale = math.max(1.0, revolutions);
  final interactiveCap = (sampleCount * 2).round();
  // A non-positive sampleCount would flow into linspace as 0 and divide by
  // zero; floor it at 1 before applying the cap.
  if (sampleCount <= 0) return 1;
  return (sampleCount * scale).round().clamp(sampleCount, interactiveCap);
}
