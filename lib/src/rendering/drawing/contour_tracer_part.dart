part of 'contour_grid.dart';

/// A line across a grid: the edges that it crosses, and how far along each.
typedef _TracedLine = ({List<int> edges, Float64List fractions, bool closed});

/// What the cells of a grid hold, and the lines through them.
///
/// None of this depends on where the grid is on the canvas, so it is worked out
/// once and used again for every frame while the view moves.
final class _Cells {
  _Cells._(this.source, this.columns, this.values, this.least, this.greatest);

  factory _Cells._from(List<double> source, int columns) {
    final values = Float64List(source.length);
    for (var i = 0; i < values.length; i++) {
      final value = source[i];
      // An infinite value still says on which side of a level the point lies.
      values[i] = value > 1e300
          ? 1e300
          : value < -1e300
          ? -1e300
          : value;
    }
    final least = Float64List(source.length);
    final greatest = Float64List(source.length);
    for (var i = 0; i < source.length; i++) {
      least[i] = greatest[i] = double.nan;
      if (i % columns == columns - 1 || i + columns >= source.length) continue;
      final a = values[i], b = values[i + 1];
      final c = values[i + columns], d = values[i + columns + 1];
      if (a.isNaN || b.isNaN || c.isNaN || d.isNaN) continue;
      least[i] = math.min(math.min(a, b), math.min(c, d));
      greatest[i] = math.max(math.max(a, b), math.max(c, d));
    }
    return _Cells._(source, columns, values, least, greatest);
  }

  /// The cells of [source], which nobody changes after sampling.
  static _Cells of(List<double> source, int columns) {
    final known = _known[source];
    if (known != null && known.columns == columns) return known;
    return _known[source] = _Cells._from(source, columns);
  }

  static final _known = Expando<_Cells>();

  /// The values as they were sampled.
  final List<double> source;

  final int columns;

  /// The values without infinity.
  final Float64List values;

  /// The least and the greatest corner of the cell above and to the right of
  /// each point. NaN for a cell with a missing corner.
  final Float64List least, greatest;

  final _traced = <(double, bool), List<_TracedLine>>{};

  List<double>? _bounds;
  List<Path> _regions = const [];

  /// The areas between each of the [bounds] and the next one, on a canvas where
  /// every column and every row is one unit.
  List<Path> regions(List<double> bounds) {
    if (!listEquals(_bounds, bounds)) {
      _bounds = bounds;
      _regions = _RegionBuilder(
        this,
        bounds,
        _count(columns),
        _count(values.length ~/ columns),
      ).build();
    }
    return _regions;
  }

  static Float64List _count(int count) {
    final out = Float64List(count);
    for (var i = 1; i < count; i++) {
      out[i] = i.toDouble();
    }
    return out;
  }

  /// The lines where the function crosses [level].
  List<_TracedLine> trace(double level, {required bool skipJumps}) {
    // A level that follows a slider would leave its lines here forever.
    if (_traced.length > 200) _traced.clear();
    final known = _traced[(level, skipJumps)];
    if (known != null) return known;
    // Kept for the other levels, but not for as long as the grid.
    final notes = _notes?.target ?? _TracerNotes(values.length);
    _notes = WeakReference(notes);
    return _traced[(level, skipJumps)] = _ContourTracer(
      this,
      level,
      notes,
      skipJumps: skipJumps,
    ).trace();
  }

  WeakReference<_TracerNotes>? _notes;
}

/// What a tracer writes down for each edge while it follows one level.
///
/// It is as large as the grid, and a line touches little of it. So the levels
/// of a grid share one, and each of them wipes what it wrote.
final class _TracerNotes {
  _TracerNotes(int points)
    : links = Int32List(points * 4),
      fractions = Float64List(points * 2),
      used = Uint8List(points * 2);

  /// Two places for each edge: the edges that it is connected to, plus one, as
  /// 0 means none.
  final Int32List links;

  /// How far along each edge the level is crossed, plus one, as 0 means that it
  /// isn't known yet. -1 where the function jumps over the level.
  final Float64List fractions;

  /// 1 for the edges that already are in a line.
  final Uint8List used;

  /// The edges in [fractions].
  final touched = <int>[];

  void wipe() {
    for (final edge in touched) {
      links[edge * 2] = links[edge * 2 + 1] = 0;
      fractions[edge] = 0;
      used[edge] = 0;
    }
    touched.clear();
  }
}

/// Marching squares that remembers which grid edge every crossing lies on.
///
/// A crossing belongs to the two cells beside its edge, so equal edge numbers
/// connect the pieces exactly, without comparing coordinates.
///
/// Edges are numbered by their lower-left point, first the horizontal ones and
/// then the vertical ones.
final class _ContourTracer {
  _ContourTracer(this.cells, this.level, this._notes, {required this.skipJumps})
    : _points = cells.values.length;

  final _Cells cells;
  final double level;
  final bool skipJumps;
  final int _points;

  final _TracerNotes _notes;
  late final Int32List _links = _notes.links;
  late final Float64List _fractions = _notes.fractions;

  /// The edges with a connection, in the order in which they were found.
  final _found = <int>[];

  List<_TracedLine> trace() {
    final least = cells.least;
    final greatest = cells.greatest;
    for (var cell = 0; cell < _points; cell++) {
      if (least[cell] < level && greatest[cell] >= level) _visit(cell);
    }
    final lines = _joined();
    _notes.wipe();
    return lines;
  }

  void _visit(int low) {
    final values = cells.values;
    final high = low + cells.columns;
    final topLeft = values[high];
    final topRight = values[high + 1];
    final bottomRight = values[low + 1];
    final bottomLeft = values[low];
    final sides =
        (topLeft >= level ? 1 : 0) |
        (topRight >= level ? 2 : 0) |
        (bottomRight >= level ? 4 : 0) |
        (bottomLeft >= level ? 8 : 0);

    final top = high;
    final bottom = low;
    final left = _points + low;
    final right = left + 1;
    switch (sides) {
      case 1 || 14:
        _link(left, top);
      case 2 || 13:
        _link(top, right);
      case 3 || 12:
        _link(left, right);
      case 4 || 11:
        _link(right, bottom);
      case 6 || 9:
        _link(top, bottom);
      case 7 || 8:
        _link(left, bottom);
      // Two opposite corners are above the level. The middle of the cell
      // decides whether they are connected.
      case 5 || 10:
        // Dividing first keeps the sum of four huge values finite.
        final centerAbove =
            topLeft / 4 + topRight / 4 + bottomRight / 4 + bottomLeft / 4 >=
            level;
        if (centerAbove == (sides == 5)) {
          _link(top, right);
          _link(left, bottom);
        } else {
          _link(left, top);
          _link(bottom, right);
        }
    }
  }

  void _link(int a, int b) {
    if (_fractionAt(a) < 0 || _fractionAt(b) < 0) return;
    _addLink(a, b);
    _addLink(b, a);
  }

  void _addLink(int from, int to) {
    final first = from * 2;
    if (_links[first] == 0) {
      _links[first] = to + 1;
      _found.add(from);
    } else {
      _links[first + 1] = to + 1;
    }
  }

  double _fractionAt(int edge) {
    final known = _fractions[edge];
    if (known != 0) return known;
    _notes.touched.add(edge);
    return _fractions[edge] = _findFraction(edge);
  }

  double _findFraction(int edge) {
    final columns = cells.columns;
    final vertical = edge >= _points;
    final start = vertical ? edge - _points : edge;
    final step = vertical ? columns : 1;
    final a = cells.values[start];
    final b = cells.values[start + step];
    if (skipJumps) {
      final index = vertical ? start ~/ columns : start % columns;
      final count = vertical ? _points ~/ columns : columns;
      if (index > 0 && index + 2 < count) {
        final before = cells.source[start - step];
        final after = cells.source[start + 2 * step];
        if (_isJump(before - level, a - level, b - level, after - level)) {
          return -1;
        }
      }
    }
    return 1 + _edgeFraction(a, b, level);
  }

  /// Whether values around a change of sign describe a pole or a step.
  static bool _isJump(double before, double a, double b, double after) {
    if (before.isNaN || after.isNaN) return false;
    if ((before >= 0) != (a >= 0) || (after >= 0) != (b >= 0)) return false;
    // Toward a real crossing the values shrink on at least one side.
    if (a.abs() > before.abs() && b.abs() > after.abs()) return true;
    // Constant on both sides, with a step between them.
    final flat = 1e-9 * (b - a).abs();
    return (a - before).abs() <= flat && (b - after).abs() <= flat;
  }

  List<_TracedLine> _joined() {
    final used = _notes.used;
    _TracedLine walk(int start, {required bool loop}) {
      final edges = [start];
      used[start] = 1;
      for (var current = start; ;) {
        final first = _links[current * 2] - 1;
        final second = _links[current * 2 + 1] - 1;
        final next = first >= 0 && used[first] == 0
            ? first
            : second >= 0 && used[second] == 0
            ? second
            : -1;
        if (next < 0) break;
        edges.add(next);
        used[next] = 1;
        current = next;
      }
      final fractions = Float64List(edges.length);
      for (var i = 0; i < edges.length; i++) {
        fractions[i] = _fractions[edges[i]] - 1;
      }
      return (
        edges: edges,
        fractions: fractions,
        closed: loop && edges.length > 2,
      );
    }

    // Lines with two ends first, then what is left are loops.
    return [
      for (final edge in _found)
        if (_links[edge * 2 + 1] == 0 && used[edge] == 0)
          walk(edge, loop: false),
      for (final edge in _found)
        if (used[edge] == 0) walk(edge, loop: true),
    ];
  }
}
