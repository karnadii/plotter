import 'dart:ui' show Offset;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import 'plot_geometry.dart';

/// A conic section: every point where
/// `a*x^2 + b*x*y + c*y^2 + d*x + e*y + f` is zero.
///
/// That is an ellipse, a circle, a parabola, a hyperbola, or, when the
/// coefficients degenerate, one or two lines, a point or nothing. The
/// constructors build one from its foci or from points on it, and
/// `ConicSeries.of` draws it.
@immutable
final class PlotConic extends Equatable {
  /// The conic with these coefficients.
  const PlotConic({
    this.a = 0,
    this.b = 0,
    this.c = 0,
    this.d = 0,
    this.e = 0,
    this.f = 0,
  });

  /// The parabola of all points as far from [focus] as from [directrix].
  factory PlotConic.parabola({
    required Offset focus,
    required PlotLine directrix,
  }) {
    // |P - focus|^2 = (n . P - k)^2, with n the unit normal of the directrix.
    final way = directrix.$2 - directrix.$1;
    final n = Offset(-way.dy, way.dx) / way.distance;
    final k = n.dx * directrix.$1.dx + n.dy * directrix.$1.dy;
    return PlotConic(
      a: 1 - n.dx * n.dx,
      b: -2 * n.dx * n.dy,
      c: 1 - n.dy * n.dy,
      d: 2 * (k * n.dx - focus.dx),
      e: 2 * (k * n.dy - focus.dy),
      f: focus.distanceSquared - k * k,
    );
  }

  /// The ellipse with these foci that goes through [point].
  factory PlotConic.ellipse({
    required Offset focus1,
    required Offset focus2,
    required Offset point,
  }) => PlotConic._withFoci(
    focus1,
    focus2,
    ((point - focus1).distance + (point - focus2).distance) / 2,
  );

  /// The hyperbola with these foci that goes through [point].
  factory PlotConic.hyperbola({
    required Offset focus1,
    required Offset focus2,
    required Offset point,
  }) => PlotConic._withFoci(
    focus1,
    focus2,
    ((point - focus1).distance - (point - focus2).distance).abs() / 2,
  );

  // With m the middle and h half the way between the foci, both curves are
  // r^2 |P - m|^2 - (h . (P - m))^2 = r^2 (r^2 - |h|^2).
  factory PlotConic._withFoci(Offset focus1, Offset focus2, double r) {
    final m = (focus1 + focus2) / 2;
    final h = (focus2 - focus1) / 2;
    final a = r * r - h.dx * h.dx;
    final b = -2 * h.dx * h.dy;
    final c = r * r - h.dy * h.dy;
    return PlotConic(
      a: a,
      b: b,
      c: c,
      d: -2 * a * m.dx - b * m.dy,
      e: -2 * c * m.dy - b * m.dx,
      f:
          a * m.dx * m.dx +
          b * m.dx * m.dy +
          c * m.dy * m.dy -
          r * r * (r * r - h.distanceSquared),
    );
  }

  /// The conic through five points, or `null` when more than one goes through
  /// them, as when four of them lie on one line.
  static PlotConic? through(List<Offset> points) {
    if (points.length != 5 || !points.every((p) => p.isFinite)) return null;
    // Around the middle of the points and at their size, so that the numbers
    // stay small.
    final middle = points.reduce((a, b) => a + b) / 5;
    var size = 0.0;
    for (final p in points) {
      if ((p - middle).distance > size) size = (p - middle).distance;
    }
    if (size == 0) return null;
    final rows = [
      for (final p in points)
        if ((p - middle) / size case Offset(:final dx, :final dy))
          [dx * dx, dx * dy, dy * dy, dx, dy, 1.0],
    ];
    final k = _nullVector(rows);
    if (k == null) return null;
    // Back to data coordinates: x becomes (x - middle.dx) / size.
    final [a, b, c, d, e, f] = k;
    final (x, y) = (middle.dx, middle.dy);
    return PlotConic(
      a: a,
      b: b,
      c: c,
      d: d * size - 2 * a * x - b * y,
      e: e * size - 2 * c * y - b * x,
      f:
          a * x * x +
          b * x * y +
          c * y * y -
          (d * x + e * y) * size +
          f * size * size,
    );
  }

  /// The factor of `x^2`.
  final double a;

  /// The factor of `x*y`.
  final double b;

  /// The factor of `y^2`.
  final double c;

  /// The factor of `x`.
  final double d;

  /// The factor of `y`.
  final double e;

  /// The constant term.
  final double f;

  /// The value of the left side at [p]: zero on the conic, with a different
  /// sign on each side of it.
  double valueAt(Offset p) =>
      a * p.dx * p.dx +
      b * p.dx * p.dy +
      c * p.dy * p.dy +
      d * p.dx +
      e * p.dy +
      f;

  /// The polar line of [point]: the tangent when [point] is on the conic, and
  /// otherwise the line through the points where the tangents from it touch.
  ///
  /// The center of the conic has none, so it gives `null`.
  PlotLine? polarLine(Offset point) {
    // The line n . P + k = 0.
    final n = Offset(
      a * point.dx + b / 2 * point.dy + d / 2,
      b / 2 * point.dx + c * point.dy + e / 2,
    );
    if (n == Offset.zero) return null;
    final k = d / 2 * point.dx + e / 2 * point.dy + f;
    final start = n * (-k / n.distanceSquared);
    return (start, start + Offset(-n.dy, n.dx) / n.distance);
  }

  @override
  List<Object?> get props => [a, b, c, d, e, f];
}

/// The direction that all five [rows] of six numbers map to zero, or `null`
/// when there is more than one.
List<double>? _nullVector(List<List<double>> rows) {
  const columns = 6;
  final pivots = <int>[];
  var free = -1;
  for (var column = 0; column < columns; column++) {
    final row = pivots.length;
    var best = row;
    for (var i = row; i < rows.length; i++) {
      if (rows[i][column].abs() > rows[best][column].abs()) best = i;
    }
    if (row == rows.length || rows[best][column].abs() < 1e-12) {
      if (free >= 0) return null;
      free = column;
      continue;
    }
    final swapped = rows[best];
    rows[best] = rows[row];
    rows[row] = swapped;
    for (var i = 0; i < rows.length; i++) {
      if (i == row) continue;
      final factor = rows[i][column] / swapped[column];
      for (var j = column; j < columns; j++) {
        rows[i][j] -= factor * swapped[j];
      }
    }
    pivots.add(column);
  }
  final result = List.filled(columns, 0.0)..[free] = 1;
  for (final (row, column) in pivots.indexed) {
    result[column] = -rows[row][free] / rows[row][column];
  }
  return result;
}
