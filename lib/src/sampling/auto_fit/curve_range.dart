import 'dart:math' as math;

import 'fit_box.dart';

/// Adds the values that a view should show of a curve to [span].
///
/// That is the whole range of a bounded curve. Near a pole, where the values
/// have no limit, it is the part around the usual values, so that `1/x` shows
/// its bend and not two lines along the axes.
///
/// [ys] are the values at [xs]. [refine] evaluates the curve at more places. It
/// is null when the values are all there is.
void addCurveRange(
  FitSpan span,
  List<double> xs,
  List<double> ys, {
  List<double> Function(List<double> xs)? refine,
}) {
  final positions = [for (final y in ys) span.position(y)];
  final sorted = [...positions.where((p) => p.isFinite)]..sort();
  if (sorted.isEmpty) return;
  final middle = _median(sorted);
  final usual = _median([for (final p in sorted) (p - middle).abs()]..sort());
  for (final end in {sorted.first, sorted.last}) {
    final distance = (end - middle).abs();
    if (usual == 0 || distance <= _reach * usual) {
      span.addPosition(end);
      continue;
    }
    var isPole = distance > 20 * usual;
    if (refine != null) {
      final at = positions.indexOf(end);
      isPole = _growsBetween(
        xs[math.max(0, at - 1)],
        xs[math.min(xs.length - 1, at + 1)],
        (xs) => [for (final y in refine(xs)) (span.position(y) - middle).abs()],
        limit: 4 * distance,
      );
    }
    span.addPosition(
      isPole ? middle + (end - middle).sign * _reach * usual : end,
    );
  }
}

/// How far from the middle value a curve with a pole is shown, in multiples of
/// its usual distance from there.
const double _reach = 6;

/// Whether [heightsAt] passes [limit] when the peak between [from] and [to] is
/// looked at ever more closely.
bool _growsBetween(
  double from,
  double to,
  List<double> Function(List<double> xs) heightsAt, {
  required double limit,
}) {
  const steps = 16;
  for (var round = 0; round < 4; round++) {
    final width = (to - from) / steps;
    // Not in the middle or at the ends, where a sample can hit the pole and
    // have no value.
    final xs = [for (var i = 0; i < steps; i++) from + width * (i + 0.3)];
    final heights = heightsAt(xs);
    var peak = 0;
    for (final (i, height) in heights.indexed) {
      if (height > limit) return true;
      if (height > heights[peak] || heights[peak].isNaN) peak = i;
    }
    from = xs[peak] - width;
    to = xs[peak] + width;
  }
  return false;
}

double _median(List<double> sorted) {
  final half = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[half]
      : (sorted[half - 1] + sorted[half]) / 2;
}
