// Bézier curves of any degree: a point on one, how far it reaches, and one
// that follows a line drawn by hand.

import 'dart:ui' show Offset;

/// The point at [t], from 0 to 1, of the curve that the control points
/// `points[first]` to `points[first + degree]` describe.
Offset bezierPoint(List<Offset> points, int first, int degree, double t) {
  final rest = 1 - t;
  var (x, y) = (points[first].dx, points[first].dy);
  var weight = 1.0; // binomial(degree, i) * t^i
  for (var i = 1; i <= degree; i++) {
    weight *= t * (degree - i + 1) / i;
    x = x * rest + weight * points[first + i].dx;
    y = y * rest + weight * points[first + i].dy;
  }
  return Offset(x, y);
}

/// The values of `t` strictly between 0 and 1 where the curve turns back in x or
/// in y. Together with its two ends they are as far as the curve reaches.
List<double> bezierTurns(List<Offset> points, int first, int degree) => [
  for (final coordinate in [(Offset p) => p.dx, (Offset p) => p.dy])
    ..._zeros([
      for (var i = first; i < first + degree; i++)
        coordinate(points[i + 1]) - coordinate(points[i]),
    ]),
];

/// The zeros between 0 and 1 of the polynomial with these Bézier [coefficients].
///
/// Between two turns a polynomial only rises or only falls, so it has at most
/// one zero there. The turns are the zeros of the derivative, which is a
/// polynomial of one degree less.
List<double> _zeros(List<double> coefficients) {
  final degree = coefficients.length - 1;
  if (degree < 1 ||
      coefficients.every((c) => c >= 0) ||
      coefficients.every((c) => c <= 0)) {
    return const [];
  }
  final points = [for (final c in coefficients) Offset(c, 0)];
  double valueAt(double t) => bezierPoint(points, 0, degree, t).dx;
  final turns = _zeros([
    for (var i = 0; i < degree; i++) coefficients[i + 1] - coefficients[i],
  ]);
  final stops = [0.0, ...turns, 1.0];
  final zeros = <double>[];
  for (var i = 1; i < stops.length; i++) {
    var (from, to) = (stops[i - 1], stops[i]);
    final rises = valueAt(to) > 0;
    if ((valueAt(from) > 0) == rises) continue;
    for (var step = 0; step < 52; step++) {
      final middle = (from + to) / 2;
      (valueAt(middle) > 0) == rises ? to = middle : from = middle;
    }
    zeros.add((from + to) / 2);
  }
  return zeros;
}

/// The control points of cubic pieces that pass within [tolerance] of every
/// point of [drawn], in about as few pieces as that takes. Each piece starts
/// where the one before ends.
///
/// This is Philip J. Schneider's method (Graphics Gems, 1990): fit one piece,
/// and where that misses by too much, split it at the worst point. The curve
/// goes on smoothly there, unless the drawn line has a corner.
List<Offset> fitBezier(List<Offset> drawn, double tolerance) {
  final points = <Offset>[];
  for (final p in drawn) {
    if (p.isFinite && (points.isEmpty || p != points.last)) points.add(p);
  }
  if (points.length < 2) return const [];
  final result = [points.first];
  _fit(points, 0, points.length - 1, null, null, tolerance, result);
  return result;
}

/// Adds the pieces that follow `points[first]` to `points[last]`.
///
/// They leave the first point in the direction [leave], and [arrive] points back
/// from the last one. Without a direction the points decide.
void _fit(
  List<Offset> points,
  int first,
  int last,
  Offset? leave,
  Offset? arrive,
  double tolerance,
  List<Offset> result,
) {
  final at = _byLength(points, first, last);
  var worst = first;
  for (var round = 0; round < 8; round++) {
    final piece = _leastSquares(points, first, last, at, leave, arrive);
    var distance = 0.0;
    for (var i = first + 1; i < last; i++) {
      final miss =
          (bezierPoint(piece, 0, 3, at[i - first]) - points[i]).distance;
      if (miss >= distance) (worst, distance) = (i, miss);
    }
    if (last - first == 1 || distance <= tolerance) {
      result.addAll(piece.skip(1));
      return;
    }
    // Better guesses of where each point belongs help only when it is close.
    if (distance > 4 * tolerance) break;
    for (var i = first + 1; i < last; i++) {
      at[i - first] = _closer(piece, points[i], at[i - first]);
    }
  }

  var back = _heading(points, worst, -1, tolerance);
  var on = _heading(points, worst, 1, tolerance);
  if (_dot(back, on) < -0.5) {
    // Less than a 60 degree turn: go straight through.
    back = _unit(back - on);
    on = -back;
  }
  _fit(points, first, worst, leave, back, tolerance, result);
  _fit(points, worst, last, on, arrive, tolerance, result);
}

/// The direction in which the line leaves `points[from]` when it is followed
/// with [step]: the average over a stretch that is long enough to even out an
/// unsteady hand.
Offset _heading(List<Offset> points, int from, int step, double tolerance) {
  var sum = Offset.zero;
  for (var i = from + step; i >= 0 && i < points.length; i += step) {
    final way = points[i] - points[from];
    sum += way;
    if (way.distance > 5 * tolerance) break;
  }
  return _unit(sum);
}

/// How far along the line each point is, from 0 to 1.
List<double> _byLength(List<Offset> points, int first, int last) {
  final at = [0.0];
  for (var i = first + 1; i <= last; i++) {
    at.add(at.last + (points[i] - points[i - 1]).distance);
  }
  final length = at.last;
  return [for (final a in at) a / length];
}

/// The cubic between two points of the line that is closest to the ones in
/// between, when each of them belongs to its place in [at].
List<Offset> _leastSquares(
  List<Offset> points,
  int first,
  int last,
  List<double> at,
  Offset? leave,
  Offset? arrive,
) {
  final (start, end) = (points[first], points[last]);
  // What to find: how far the second control point lies from the start in each
  // of these directions, and the third one from the end.
  const free = [Offset(1, 0), Offset(0, 1)];
  final ways = [
    for (final way in leave == null ? free : [leave]) (way, atEnd: false),
    for (final way in arrive == null ? free : [arrive]) (way, atEnd: true),
  ];
  final products = [for (final _ in ways) List.filled(ways.length, 0.0)];
  final wanted = List.filled(ways.length, 0.0);
  for (var i = first + 1; i < last; i++) {
    final t = at[i - first];
    final u = 1 - t;
    final (nearStart, nearEnd) = (3 * u * u * t, 3 * u * t * t);
    final rest =
        points[i] -
        start * (u * u * u + nearStart) -
        end * (t * t * t + nearEnd);
    final pulls = [
      for (final (way, :atEnd) in ways) way * (atEnd ? nearEnd : nearStart),
    ];
    for (final (row, pull) in pulls.indexed) {
      wanted[row] += _dot(pull, rest);
      for (final (column, other) in pulls.indexed) {
        products[row][column] += _dot(pull, other);
      }
    }
  }
  final lengths = _solve(products, wanted);
  var (handle0, handle1) = (Offset.zero, Offset.zero);
  var forward = lengths != null;
  for (final (i, (way, :atEnd)) in ways.indexed) {
    if (lengths == null) break;
    atEnd ? handle1 += way * lengths[i] : handle0 += way * lengths[i];
    if ((atEnd ? arrive : leave) != null && lengths[i] <= 0) forward = false;
  }
  if (!forward) {
    // Too few points to tell: a third of the way is what a straight line has.
    final way = end - start;
    handle0 = (leave ?? _unit(way)) * (way.distance / 3);
    handle1 = (arrive ?? -_unit(way)) * (way.distance / 3);
  }
  return [start, start + handle0, end + handle1, end];
}

/// The solution of the equations with the factors [rows], which are symmetric
/// and positive, or `null` when they leave it open.
List<double>? _solve(List<List<double>> rows, List<double> values) {
  final count = values.length;
  for (var i = 0; i < count; i++) {
    if (!(rows[i][i] > 1e-6)) return null;
    for (var j = i + 1; j < count; j++) {
      final factor = rows[j][i] / rows[i][i];
      for (var k = i; k < count; k++) {
        rows[j][k] -= factor * rows[i][k];
      }
      values[j] -= factor * values[i];
    }
  }
  for (var i = count - 1; i >= 0; i--) {
    for (var j = i + 1; j < count; j++) {
      values[i] -= rows[i][j] * values[j];
    }
    values[i] /= rows[i][i];
  }
  return values;
}

/// One step of Newton's method towards the place on [piece] next to [point].
double _closer(List<Offset> piece, Offset point, double t) {
  final slopes = [for (var i = 0; i < 3; i++) (piece[i + 1] - piece[i]) * 3];
  final bends = [for (var i = 0; i < 2; i++) (slopes[i + 1] - slopes[i]) * 2];
  final way = bezierPoint(piece, 0, 3, t) - point;
  final slope = bezierPoint(slopes, 0, 2, t);
  final change = _dot(slope, slope) + _dot(way, bezierPoint(bends, 0, 1, t));
  if (change == 0) return t;
  return (t - _dot(way, slope) / change).clamp(0.0, 1.0);
}

double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

Offset _unit(Offset v) => v == Offset.zero ? v : v / v.distance;
