import 'dart:math' as math;
import 'dart:typed_data';

/// About ten round values spread over the finite [values] of a grid.
///
/// The outermost two percent are left out, so that a pole does not claim the
/// levels for itself. The result is empty when the grid is flat or has no
/// values.
List<double> contourLevelsFor(Iterable<double> values) {
  final finite = Float64List.fromList([
    for (final v in values)
      if (v.isFinite) v,
  ]);
  if (finite.isEmpty) return const [];
  int at(double fraction) => (fraction * (finite.length - 1)).round();
  final low = _select(finite, at(0.02));
  final span = _select(finite, at(0.98)) - low;
  if (!(span > 0) || !span.isFinite) return const [];

  final rough = span / 12;
  final power = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
  if (power == 0) return const [];
  final step =
      power *
      switch (rough / power) {
        < 1.5 => 1,
        < 3.5 => 2,
        < 7.5 => 5,
        _ => 10,
      };
  // A field that hardly varies around a large value has no room for steps.
  if (low + step == low) return const [];
  final first = (low / step).ceil();
  return [
    for (var i = first; i * step <= low + span; i++)
      // Rounded to the step's own digits: 0.3 instead of 0.30000000000000004.
      double.parse((i * step).toStringAsPrecision(12)),
  ];
}

/// The value that would be at [index] if [values] were sorted.
///
/// Only as much is put in order as that takes, because a grid can have more than
/// 50,000 values and a new one comes in every frame of an animation.
double _select(Float64List values, int index) {
  var left = 0;
  var right = values.length - 1;
  while (left < right) {
    final pivot = values[(left + right) >> 1];
    var i = left;
    var j = right;
    while (i <= j) {
      while (values[i] < pivot) {
        i++;
      }
      while (values[j] > pivot) {
        j--;
      }
      if (i > j) break;
      final value = values[i];
      values[i++] = values[j];
      values[j--] = value;
    }
    if (index <= j) {
      right = j;
    } else if (index >= i) {
      left = i;
    } else {
      break;
    }
  }
  return values[index];
}
