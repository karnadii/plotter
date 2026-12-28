import 'dart:math' as math;

import '../series/poi_kind.dart';
import 'sampled_curve.dart';

/// Finds intersections of two sampled curves within `[xMin, xMax]`.
///
/// Works on the sampled geometry alone, without evaluating anything again. Only
/// pieces that are drawn as connected lines can intersect, so nothing is
/// reported where a curve jumps over the other one at an asymptote. Where the
/// two curves coincide there is no single point to report.
///
/// The result is ordered by `x` for two function graphs and by position along
/// [a] when either curve doubles back on itself, like a circle does.
List<SampledPoint> sampleIntersections(
  SampledCurve a,
  SampledCurve b, {
  required double xMin,
  required double xMax,
}) {
  if (!(xMax > xMin)) return const [];
  final piecesOfA = _connectedPieces(a);
  final piecesOfB = _connectedPieces(b);
  if (piecesOfA.isEmpty || piecesOfB.isEmpty) return const [];

  final hits = <SampledPoint>[];
  void add(double x, double y) {
    if (!x.isFinite || !y.isFinite || x < xMin || x > xMax) return;
    hits.add(
      SampledPoint(x: x, y: y, valid: true, poiKind: PoiKind.intersection),
    );
  }

  if (_isGraph(piecesOfA) && _isGraph(piecesOfB)) {
    _intersectGraphs(piecesOfA, piecesOfB, add);
  } else {
    _intersectPolylines(piecesOfA, piecesOfB, add);
  }
  return hits;
}

/// One straight piece between two neighbouring samples.
typedef _Piece = ({SampledPoint from, SampledPoint to});

List<_Piece> _connectedPieces(SampledCurve curve) {
  final points = curve.points;
  final starts = curve.segmentStarts.toSet();
  return [
    for (var i = 1; i < points.length; i++)
      if (points[i - 1].valid && points[i].valid && !starts.contains(i))
        (from: points[i - 1], to: points[i]),
  ];
}

bool _isGraph(List<_Piece> pieces) {
  var x = double.negativeInfinity;
  for (final piece in pieces) {
    if (piece.from.x < x || piece.to.x < piece.from.x) return false;
    x = piece.to.x;
  }
  return true;
}

double _yAt(_Piece piece, double x) {
  final width = piece.to.x - piece.from.x;
  if (width <= 0) return piece.to.y;
  final t = (x - piece.from.x) / width;
  return piece.from.y + t * (piece.to.y - piece.from.y);
}

/// Walks both graphs from left to right and watches the sign of their
/// difference on every stretch where both exist.
void _intersectGraphs(
  List<_Piece> a,
  List<_Piece> b,
  void Function(double x, double y) add,
) {
  var i = 0;
  var j = 0;
  // Where the previous stretch ended, and what the difference was at its start.
  var previousEnd = double.negativeInfinity;
  var previousDifference = 0.0;
  var endedOnZero = false;
  while (i < a.length && j < b.length) {
    final pa = a[i];
    final pb = b[j];
    final from = math.max(pa.from.x, pb.from.x);
    final to = math.min(pa.to.x, pb.to.x);
    if (to > from) {
      final before = _yAt(pa, from) - _yAt(pb, from);
      final after = _yAt(pa, to) - _yAt(pb, to);
      final connected = from == previousEnd;
      if (endedOnZero && (!connected || after != 0)) {
        // The curves met at the end of the last stretch and are apart again,
        // or one of them ended there. A stretch in common has no single point.
        if (previousDifference != 0) add(previousEnd, _yAt(a[i], previousEnd));
      }
      if (before == 0 && after != 0 && !connected) add(from, _yAt(pa, from));
      if ((before < 0 && after > 0) || (before > 0 && after < 0)) {
        // Halving first keeps the difference of two huge values finite.
        final t = (before / 2) / (before / 2 - after / 2);
        final x = from + t * (to - from);
        add(x, (_yAt(pa, x) + _yAt(pb, x)) / 2);
      }
      endedOnZero = after == 0;
      previousDifference = before;
      previousEnd = to;
    }
    // Both advance when they end together, so no piece is compared twice.
    if (pa.to.x <= pb.to.x) i++;
    if (pb.to.x <= pa.to.x) j++;
  }
  if (endedOnZero && previousDifference != 0) {
    add(previousEnd, _yAt(a[math.min(i, a.length - 1)], previousEnd));
  }
}

/// Tests the pieces of two arbitrary polylines against each other.
///
/// The pieces of [b] are sorted into vertical strips, so a piece of [a] only
/// meets the few that can touch it.
void _intersectPolylines(
  List<_Piece> a,
  List<_Piece> b,
  void Function(double x, double y) add,
) {
  var left = double.infinity;
  var right = double.negativeInfinity;
  for (final piece in b) {
    left = math.min(left, math.min(piece.from.x, piece.to.x));
    right = math.max(right, math.max(piece.from.x, piece.to.x));
  }
  final strips = math.min(512, b.length);
  final width = (right - left) / strips;
  if (!width.isFinite) return;
  int stripOf(double x) =>
      width == 0 ? 0 : ((x - left) / width).floor().clamp(0, strips - 1);
  final byStrip = List.generate(strips, (_) => <int>[]);
  for (final (index, piece) in b.indexed) {
    final first = stripOf(math.min(piece.from.x, piece.to.x));
    final last = stripOf(math.max(piece.from.x, piece.to.x));
    for (var s = first; s <= last; s++) {
      byStrip[s].add(index);
    }
  }

  ({double x, double y})? previous;
  for (final pa in a) {
    final low = math.min(pa.from.x, pa.to.x);
    final high = math.max(pa.from.x, pa.to.x);
    if (high < left || low > right) continue;
    final tested = <int>{};
    for (var s = stripOf(low); s <= stripOf(high); s++) {
      for (final index in byStrip[s]) {
        if (!tested.add(index)) continue;
        final hit = _crossing(pa, b[index]);
        if (hit == null) continue;
        // A crossing on a shared sample belongs to two pieces.
        final near = 1e-9 * (right - left).abs();
        if (previous != null &&
            (hit.x - previous.x).abs() <= near &&
            (hit.y - previous.y).abs() <= near) {
          continue;
        }
        add(hit.x, hit.y);
        previous = hit;
      }
    }
  }
}

({double x, double y})? _crossing(_Piece p, _Piece q) {
  final px = p.to.x - p.from.x;
  final py = p.to.y - p.from.y;
  final qx = q.to.x - q.from.x;
  final qy = q.to.y - q.from.y;
  final cross = px * qy - py * qx;
  if (cross == 0 || !cross.isFinite) return null;
  final dx = q.from.x - p.from.x;
  final dy = q.from.y - p.from.y;
  final t = (dx * qy - dy * qx) / cross;
  final u = (dx * py - dy * px) / cross;
  if (t < 0 || t > 1 || u < 0 || u > 1) return null;
  return (x: p.from.x + t * px, y: p.from.y + t * py);
}
