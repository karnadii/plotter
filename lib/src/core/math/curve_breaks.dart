/// Finds where the graph of a function is not connected.
///
/// Samples alone cannot tell a steep line from a jump. Where two neighbouring
/// samples look suspicious, the function is evaluated ever closer to the spot
/// until the gap either closes or stays open. This also places the ends of a
/// piece exactly: `floor(x)` stops at 1 and not at the last sample before it,
/// and `sqrt(x^2 - 1)` starts on the axis.
library;

import 'dart:math' as math;

/// A sample of a function. [y] is NaN where the function has no value.
typedef CurveSample = ({double x, double y});

/// Connected pieces of a graph, and the poles between them.
typedef CurvePieces = ({List<List<CurveSample>> pieces, List<double> poles});

/// Searches the breaks of one sampled graph.
///
/// The search does not evaluate the function itself, so that a synchronous and
/// an asynchronous evaluator can both drive it:
///
/// ```dart sketch
/// final search = CurveBreakSearch(samples, mapY: mapY);
/// while (search.pending.isNotEmpty) {
///   search.supply(evaluate(search.pending));
/// }
/// final result = search.finish();
/// ```
final class CurveBreakSearch {
  /// Starts a search in [samples], ordered by x.
  ///
  /// [mapY] places a value on the canvas, where the size of a gap is judged.
  CurveBreakSearch(this.samples, {required double Function(double y) mapY})
    : _mapY = mapY {
    for (var i = 1; i < samples.length; i++) {
      if (_gaps.length >= _maxGaps) break;
      final gap = _gapAt(i);
      if (gap != null) _gaps.add(gap);
    }
    _plan();
  }

  /// Samples of the graph, ordered by x.
  final List<CurveSample> samples;

  final double Function(double y) _mapY;
  final List<_Gap> _gaps = [];

  /// A bound on the work for an expression with a gap at every other sample.
  static const int _maxGaps = 400;

  /// Every round divides a gap by eight, so fifteen reach the precision of a
  /// double from any sample distance. A graph with many breaks is zoomed out
  /// so far that nobody can tell where in a pixel each of them lies.
  int get _rounds => _isCrowded ? 6 : 15;

  bool get _isCrowded => _gaps.length > 32;
  static const int _parts = 8;

  /// Positions to evaluate next, or empty when the search is over.
  List<double> get pending => _pending;
  List<double> _pending = const [];

  bool _isValid(CurveSample s) => s.y.isFinite;

  _Gap? _gapAt(int i) {
    final a = samples[i - 1];
    final b = samples[i];
    if (!(b.x > a.x)) return null;
    if (!_isValid(a) && !_isValid(b)) return null;
    if (!_isValid(a) || !_isValid(b)) return _Gap(i, a, b);
    final jump = (_mapY(b.y) - _mapY(a.y)).abs();
    if (jump < 1.5) return null;
    double stepBetween(int j, int k) {
      if (j < 0 || k >= samples.length) return 0;
      final from = samples[j];
      final to = samples[k];
      return _isValid(from) && _isValid(to) ? _mapY(to.y) - _mapY(from.y) : 0;
    }

    final here = _mapY(b.y) - _mapY(a.y);
    final before = stepBetween(i - 2, i - 1);
    final after = stepBetween(i, i + 1);
    final around = math.max(before.abs(), after.abs());
    // Either much steeper than on both sides, or running against the trend of
    // both sides the way the samples beside a pole do.
    final against = here * before < 0 && here * after < 0;
    if (jump > 8 * around || (against && jump > around)) return _Gap(i, a, b);
    return null;
  }

  void _plan() {
    final xs = <double>[];
    for (final gap in _gaps) {
      if (gap.isDone) continue;
      gap.plan(xs, rounds: _rounds);
    }
    _pending = xs;
  }

  /// Takes the values at [pending], NaN where the function has none.
  void supply(List<double> ys) {
    var offset = 0;
    for (final gap in _gaps) {
      if (gap.isDone) continue;
      offset = gap.take(ys, offset);
    }
    _plan();
  }

  /// The connected pieces of the graph and the poles between them.
  CurvePieces finish() {
    final pieces = <List<CurveSample>>[];
    final poles = <double>[];
    var piece = <CurveSample>[];
    void endPiece() {
      if (piece.isNotEmpty) pieces.add(piece);
      piece = [];
    }

    void add(CurveSample s) {
      if (!_isValid(s)) {
        endPiece();
      } else if (piece.isEmpty || s.x > piece.last.x) {
        piece.add(s);
      }
    }

    var next = 0;
    for (var i = 0; i < samples.length; i++) {
      if (next < _gaps.length && _gaps[next].index == i) {
        final gap = _gaps[next++];
        // A crowded graph already has more samples than pixels, so it only
        // gains the exact ends of its pieces.
        if (gap.isBreak || !_isCrowded) {
          _thin(gap.leftPath, inner: gap.leftPath.lastOrNull).forEach(add);
          if (gap.isBreak) endPiece();
          _thin(
            gap.rightPath.reversed.toList(),
            inner: gap.rightPath.lastOrNull,
          ).forEach(add);
        }
        final pole = gap.pole;
        // The exact spot of a pole can be a sample, with a gap on each side.
        final known =
            pole != null &&
            poles.isNotEmpty &&
            (pole - poles.last).abs() <= gap.width * 1e-3;
        if (pole != null && !known) poles.add(pole);
      }
      add(samples[i]);
    }
    endPiece();
    return (pieces: pieces, poles: poles);
  }

  /// Drops samples that fall onto the same canvas position. The two ends stay,
  /// as the [inner] one is where the piece ends.
  List<CurveSample> _thin(List<CurveSample> path, {CurveSample? inner}) {
    if (_isCrowded) return [?inner];
    if (path.length < 3) return path;
    final out = [path.first];
    for (final s in path.skip(1).take(path.length - 2)) {
      if ((_mapY(s.y) - _mapY(out.last.y)).abs() > 0.5) out.add(s);
    }
    return out..add(path.last);
  }
}

/// Two neighbouring samples with something between them that they do not show.
final class _Gap {
  _Gap(this.index, this.a, this.b)
    : width = b.x - a.x,
      _left = a,
      _right = b,
      _jump = (b.y / 2 - a.y / 2).abs();

  /// Index of the sample on the right.
  final int index;
  final CurveSample a;
  final CurveSample b;
  final double width;

  CurveSample _left;
  CurveSample _right;

  /// Half the distance between the two values, which stays finite.
  final double _jump;

  /// Evaluated samples left and right of the narrowing gap, from the outside
  /// inward.
  final List<CurveSample> leftPath = [];
  final List<CurveSample> rightPath = [];

  bool isBreak = true;
  bool isDone = false;

  /// Where the function grows without bound, if it does.
  double? pole;

  var _round = 0;
  var _probing = false;
  List<double> _asked = const [];

  static const _probes = [4, 5, 20, 21];

  void plan(List<double> xs, {required int rounds}) {
    _asked = _probing || _round >= rounds ? const [] : _innerPositions();
    if (_asked.isEmpty) {
      // Close enough, or the two sides are neighbouring doubles.
      _probing = true;
      _asked = _probePositions();
    }
    xs.addAll(_asked);
  }

  List<double> _innerPositions() {
    const parts = CurveBreakSearch._parts;
    final step = (_right.x - _left.x) / parts;
    final xs = [for (var i = 1; i < parts; i++) _left.x + i * step];
    return xs.first > _left.x && xs.last < _right.x ? xs : const [];
  }

  /// Positions that show how the function behaves next to the gap: two steps
  /// at some distance and two right beside it.
  List<double> _probePositions() => [
    for (final n in _probes) _left.x - width * math.pow(0.5, n),
    for (final n in _probes) _right.x + width * math.pow(0.5, n),
  ];

  int take(List<double> ys, int offset) {
    double at(int i) => offset + i < ys.length ? ys[offset + i] : double.nan;
    if (_probing) {
      final left = [a.y, for (var i = 0; i < 4; i++) at(i)];
      final right = [b.y, for (var i = 4; i < 8; i++) at(i)];
      if (_growsWithoutBound(left) || _growsWithoutBound(right)) {
        final x = _left.x + (_right.x - _left.x) / 2;
        // Zero is where rounding shows most: 1e-17 is meant to be 0.
        pole = x.abs() < width * 1e-9 ? 0 : x;
      }
      isDone = true;
      return offset + 8;
    }
    _narrow([for (final (i, x) in _asked.indexed) (x: x, y: at(i))]);
    _round++;
    return offset + _asked.length;
  }

  static bool _growsWithoutBound(List<double> values) {
    final far = values[2] - values[1];
    final near = values[4] - values[3];
    // Toward an ordinary value the steps shrink along with the distance.
    // Toward a pole they grow, and toward the one of a logarithm they stay. The
    // fifteen steps in between must add up too, or the function just wobbles.
    return far != 0 && near / far > 0.5 && (values[3] - values[2]) / far > 7;
  }

  void _narrow(List<CurveSample> inner) {
    final all = [_left, ...inner, _right];
    // Where the function has no value, close in on the edge of that hole from
    // each side that has one.
    final hole = all.indexWhere((s) => !s.y.isFinite);
    if (hole >= 0) {
      final lastHole = all.lastIndexWhere((s) => !s.y.isFinite);
      if (hole > 0) {
        leftPath.addAll(all.take(hole).skip(1));
        _left = all[hole - 1];
        if (lastHole == all.length - 1) _right = all[hole];
      }
      if (hole == 0 && lastHole < all.length - 1) {
        rightPath.addAll(all.skip(lastHole + 1).toList().reversed.skip(1));
        _right = all[lastHole + 1];
        _left = all[lastHole];
        return;
      }
      if (hole > 0 && lastHole < all.length - 1) {
        // A hole in the middle, such as the exact spot of a pole. Both sides
        // are known up to it, so the gap is as narrow as it gets.
        rightPath.addAll(all.skip(lastHole + 1).toList().reversed.skip(1));
        _right = all[lastHole + 1];
        _probing = true;
      }
      return;
    }

    var widest = 0;
    var jump = -1.0;
    for (var i = 0; i < all.length - 1; i++) {
      final step = (all[i + 1].y / 2 - all[i].y / 2).abs();
      if (step > jump) {
        jump = step;
        widest = i;
      }
    }
    leftPath.addAll(all.sublist(1, widest + 1));
    rightPath.addAll(all.sublist(widest + 1, all.length - 1).reversed);
    if (a.y.isFinite && b.y.isFinite && jump < _jump / 2) {
      // The gap closes when looked at closely: steep, but connected.
      isBreak = false;
      isDone = true;
      return;
    }
    _left = all[widest];
    _right = all[widest + 1];
  }
}
