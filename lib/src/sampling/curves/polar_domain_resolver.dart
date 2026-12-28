// Shared resolution of a polar series' angle bounds. Both sampling lanes call
// these helpers so a parameter-dependent theta range behaves the same
// synchronously and asynchronously.

import '../../series/plot_series.dart';

/// A polar series' angle range after its bound expressions were evaluated.
///
/// Either bound is NaN when its expression did not evaluate to a finite
/// number; [isUsable] is then false and the lanes report a degenerate range.
typedef PolarBounds = ({double min, double max});

/// Whether [bounds] describe a drawable range: both finite, `max > min`.
bool isUsablePolarRange(PolarBounds bounds) =>
    bounds.min.isFinite && bounds.max.isFinite && bounds.max > bounds.min;

double _finiteOrNaN(double value) => value.isFinite ? value : double.nan;

/// Evaluates [series]' `thetaMin` / `thetaMax`. A numeric literal skips the
/// evaluator; an expression that throws or is not finite becomes NaN.
PolarBounds resolvePolarBoundsSync(
  PolarSeries series, {
  required double Function(String expression) evaluate,
}) {
  double bound(String expression) {
    final literal = double.tryParse(expression.trim());
    if (literal != null) return _finiteOrNaN(literal);
    try {
      return _finiteOrNaN(evaluate(expression));
    } catch (_) {
      return double.nan;
    }
  }

  return (min: bound(series.thetaMin), max: bound(series.thetaMax));
}

/// Asynchronous variant of [resolvePolarBoundsSync].
Future<PolarBounds> resolvePolarBoundsAsync(
  PolarSeries series, {
  required Future<double> Function(String expression) evaluate,
}) async {
  Future<double> bound(String expression) async {
    final literal = double.tryParse(expression.trim());
    if (literal != null) return _finiteOrNaN(literal);
    try {
      return _finiteOrNaN(await evaluate(expression));
    } catch (_) {
      return double.nan;
    }
  }

  return (min: await bound(series.thetaMin), max: await bound(series.thetaMax));
}
