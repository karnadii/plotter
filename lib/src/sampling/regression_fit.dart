import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../series/plot_series.dart';

/// Result of fitting a [RegressionSeries].
typedef RegressionFit = ({
  /// Fitted polyline across the observed x range.
  List<Offset> fitted,

  /// One entry per valid data point: observed point (dx, dy) with the
  /// fitted y stored in the Offset's dy slot (use [residualY] separately).
  List<({double x, double observed, double predicted})> samples,
});

/// Least-squares fit for a [RegressionSeries].
///
/// Polynomial fits solve the normal equations in a variable centered and
/// scaled to `[-1, 1]` with partial-pivot Gaussian elimination; singular
/// systems fall back to a constant fit at the mean y so a degenerate
/// dataset never blanks the plot.
RegressionFit fitRegression(RegressionSeries series) {
  final useLog = series.model == RegressionModel.exponential;
  final ys = <double>[];
  final validXs = <double>[];
  for (final p in series.data) {
    if (useLog && p.dy <= 0) continue;
    validXs.add(p.dx);
    ys.add(useLog ? math.log(p.dy) : p.dy);
  }
  // Every point was discarded (exponential data with no positive y).
  // There is no domain to fit — emit no geometry rather than a spurious
  // `exp(mean=0) == 1` line that would skew viewport auto-fit.
  if (validXs.isEmpty) return (fitted: const [], samples: const []);

  final minX = validXs.reduce(math.min);
  final maxX = validXs.reduce(math.max);

  if (validXs.length < 2 || maxX == minX) {
    final mean = ys.reduce((a, b) => a + b) / ys.length;
    return _constantFit(series, minX, maxX, mean, useLog, validXs, ys);
  }

  final degree = series.model == RegressionModel.linear
      ? 1
      : series.model == RegressionModel.exponential
      ? 1
      : series.degree;
  final poly = _solvePolynomial(validXs, ys, degree);
  if (poly == null) {
    final mean = ys.reduce((a, b) => a + b) / ys.length;
    return _constantFit(series, minX, maxX, mean, useLog, validXs, ys);
  }

  double predict(double x) {
    final z = (x - poly.center) / poly.scale;
    var y = poly.coefficients.last;
    for (var i = poly.coefficients.length - 2; i >= 0; i--) {
      y = y * z + poly.coefficients[i];
    }
    return useLog ? math.exp(y) : y;
  }

  final fitted = <Offset>[];
  for (var i = 0; i < series.sampleCount; i++) {
    final x = minX + (maxX - minX) * i / (series.sampleCount - 1);
    final y = predict(x);
    if (y.isFinite) fitted.add(Offset(x, y));
  }
  final samples = <({double x, double observed, double predicted})>[];
  for (var i = 0; i < validXs.length; i++) {
    final predicted = predict(validXs[i]);
    // Mirror the `fitted` guard: a non-finite prediction would map to
    // the sentinel edge and streak the residual path across the canvas.
    if (!predicted.isFinite) continue;
    samples.add((
      x: validXs[i],
      observed: useLog ? math.exp(ys[i]) : ys[i],
      predicted: predicted,
    ));
  }
  return (fitted: fitted, samples: samples);
}

RegressionFit _constantFit(
  RegressionSeries series,
  double minX,
  double maxX,
  double mean,
  bool useLog,
  List<double> xs,
  List<double> ys,
) {
  final constant = useLog ? math.exp(mean) : mean;
  final fitted = [Offset(minX, constant), Offset(maxX, constant)];
  final samples = [
    for (var i = 0; i < xs.length; i++)
      (
        x: xs[i],
        observed: useLog ? math.exp(ys[i]) : ys[i],
        predicted: constant,
      ),
  ];
  return (fitted: fitted, samples: samples);
}

/// Polynomial coefficients in the normalized variable
/// `z = (x - center) / scale`, plus the transform needed to evaluate them
/// at world x. Solving in `[-1, 1]` keeps the normal matrix well-scaled;
/// evaluating in z (rather than expanding back to raw x) keeps the
/// conditioning benefit and avoids overflow from large powers of x.
typedef _ScaledPolynomial = ({
  List<double> coefficients,
  double center,
  double scale,
});

/// Solves the degree-n polynomial normal equations; returns null when the
/// system is singular, non-finite, or yields non-finite coefficients.
_ScaledPolynomial? _solvePolynomial(
  List<double> xs,
  List<double> ys,
  int degree,
) {
  final lo = xs.reduce(math.min);
  final hi = xs.reduce(math.max);
  final center = (lo + hi) / 2;
  final scale = (hi - lo) / 2;
  if (!center.isFinite || !scale.isFinite || scale <= 0) return null;

  final zs = [for (final x in xs) (x - center) / scale];
  final n = degree + 1;
  final matrix = List<List<double>>.generate(
    n,
    (i) => List<double>.filled(n + 1, 0),
  );
  for (var i = 0; i < n; i++) {
    for (var j = 0; j < n; j++) {
      matrix[i][j] = _powerSum(zs, i + j);
    }
    matrix[i][n] = _weightedSum(zs, ys, i);
  }

  // A fixed absolute tolerance rejects legitimate small pivots once the
  // matrix is scaled, and a fixed tiny tolerance admits a degenerate
  // system. Scale the threshold to the matrix's own magnitude instead.
  var matrixScale = 0.0;
  for (final row in matrix) {
    for (var j = 0; j <= n; j++) {
      final value = row[j];
      if (!value.isFinite) return null;
      // Rank depends on the coefficient block, never the units of y.
      if (j < n) matrixScale = math.max(matrixScale, value.abs());
    }
  }
  final tolerance = 1e-12 * (matrixScale > 0 ? matrixScale : 1.0);

  // Partial-pivot Gaussian elimination.
  for (var col = 0; col < n; col++) {
    var pivot = col;
    for (var row = col + 1; row < n; row++) {
      if (matrix[row][col].abs() > matrix[pivot][col].abs()) pivot = row;
    }
    final pivotValue = matrix[pivot][col];
    if (!pivotValue.isFinite || pivotValue.abs() < tolerance) return null;
    if (pivot != col) {
      final tmp = matrix[pivot];
      matrix[pivot] = matrix[col];
      matrix[col] = tmp;
    }
    final div = matrix[col][col];
    for (var j = col; j <= n; j++) {
      matrix[col][j] /= div;
    }
    for (var row = 0; row < n; row++) {
      if (row == col) continue;
      final factor = matrix[row][col];
      if (factor == 0) continue;
      for (var j = col; j <= n; j++) {
        matrix[row][j] -= factor * matrix[col][j];
      }
    }
  }
  final coefficients = [for (var i = 0; i < n; i++) matrix[i][n]];
  // An Inf pivot can poison the whole back-substitution into NaNs; those
  // must not be reported as a successful fit (the caller's `_constantFit`
  // fallback is the intended recovery path).
  if (coefficients.any((c) => !c.isFinite)) return null;
  return (coefficients: coefficients, center: center, scale: scale);
}

double _powerSum(List<double> xs, int power) {
  var sum = 0.0;
  for (final x in xs) {
    var term = 1.0;
    for (var i = 0; i < power; i++) {
      term *= x;
    }
    sum += term;
  }
  return sum;
}

double _weightedSum(List<double> xs, List<double> ys, int power) {
  var sum = 0.0;
  for (var i = 0; i < xs.length; i++) {
    var term = 1.0;
    for (var p = 0; p < power; p++) {
      term *= xs[i];
    }
    sum += term * ys[i];
  }
  return sum;
}
