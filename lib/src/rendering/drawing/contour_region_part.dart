part of 'contour_grid.dart';

/// Builds the areas between neighbouring bounds in one pass over the cells.
final class _RegionBuilder {
  _RegionBuilder(this.cells, this.bounds, this.columnX, this.rowY)
    : _paths = [for (var i = 1; i < bounds.length; i++) Path()],
      _strips = [
        for (var i = 1; i < bounds.length; i++) _Strip(columnX.length),
      ];

  final _Cells cells;

  /// Ascending values. An area reaches from one of them to the next.
  final List<double> bounds;

  /// Where the columns and the rows of the grid are.
  final Float64List columnX, rowY;

  final List<Path> _paths;

  /// The strip of each area that the row has reached.
  final List<_Strip> _strips;

  // One polygon while it is cut. Eight corners are the most that a cell can get,
  // from two cuts.
  final _x = [Float64List(10), Float64List(10), Float64List(10)];
  final _y = [Float64List(10), Float64List(10), Float64List(10)];
  final _z = [Float64List(10), Float64List(10), Float64List(10)];

  /// The area that [value] lies in, or -1 below the first one.
  int _areaOf(double value) {
    var area = -1;
    while (area + 1 < bounds.length && bounds[area + 1] <= value) {
      area++;
    }
    return area;
  }

  List<Path> build() {
    final columns = columnX.length;
    final areas = _paths.length;
    for (var row = 0; row < rowY.length - 1; row++) {
      final bottom = rowY[row];
      final top = rowY[row + 1];
      for (var column = 0; column < columns - 1; column++) {
        final low = row * columns + column;
        final least = cells.least[low];
        if (least.isNaN) continue;
        final first = _areaOf(least);
        final last = _areaOf(cells.greatest[low]);
        if (first == last) {
          if (first < 0 || first >= areas) continue;
          _strips[first].addWhole(
            _paths[first],
            column,
            columnX[column],
            columnX[column + 1],
            top,
            bottom,
          );
          continue;
        }
        // All areas of a cell cut it the same way, or slivers stay empty
        // between them.
        var isSaddle = false;
        for (var i = first + 1; i <= last; i++) {
          isSaddle = isSaddle || _isSaddle(low, bounds[i]);
        }
        for (
          var area = math.max(first, 0);
          area <= last && area < areas;
          area++
        ) {
          _addCell(low, column, row, area, isSaddle: isSaddle);
        }
      }
      for (var area = 0; area < areas; area++) {
        _strips[area].end(_paths[area]);
      }
    }
    return _paths;
  }

  void _addCell(
    int low,
    int column,
    int row,
    int area, {
    required bool isSaddle,
  }) {
    final left = columnX[column], right = columnX[column + 1];
    final bottom = rowY[row], top = rowY[row + 1];
    final values = cells.values;
    final high = low + cells.columns;
    final a = values[high], b = values[high + 1];
    final c = values[low + 1], d = values[low];
    if (!isSaddle) {
      _set(0, left, top, a);
      _set(1, right, top, b);
      _set(2, right, bottom, c);
      _set(3, left, bottom, d);
      final count = _cutOut(4, area);
      if (count > 2) {
        _strips[area].addPart(
          _paths[area],
          column,
          left,
          right,
          _x[2],
          _y[2],
          count,
        );
      }
      return;
    }
    // Four triangles that meet in the middle, whose value decides which of the
    // opposite corners belong together.
    void addTriangle(
      double x1,
      double y1,
      double z1,
      double x2,
      double y2,
      double z2,
    ) {
      _set(0, x1, y1, z1);
      _set(1, x2, y2, z2);
      _set(
        2,
        (left + right) / 2,
        (bottom + top) / 2,
        a / 4 + b / 4 + c / 4 + d / 4,
      );
      _addPolygon(_cutOut(3, area), area);
    }

    addTriangle(left, top, a, right, top, b);
    addTriangle(right, top, b, right, bottom, c);
    addTriangle(right, bottom, c, left, bottom, d);
    addTriangle(left, bottom, d, left, top, a);
  }

  /// Whether opposite corners lie on the same side of [level] and neighbouring
  /// ones on different sides.
  bool _isSaddle(int low, double level) {
    final values = cells.values;
    final high = low + cells.columns;
    final side = values[low] >= level;
    return side == (values[high + 1] >= level) &&
        side != (values[low + 1] >= level) &&
        side != (values[high] >= level);
  }

  void _set(int corner, double x, double y, double z) {
    _x[0][corner] = x;
    _y[0][corner] = y;
    _z[0][corner] = z;
  }

  /// Cuts [area] out of the polygon with [count] corners, and returns how many
  /// corners that has.
  int _cutOut(int count, int area) {
    final above = _cut(0, count, bounds[area], keepsAbove: true);
    return _cut(1, above, bounds[area + 1], keepsAbove: false);
  }

  void _addPolygon(int count, int area) {
    if (count < 3) return;
    final x = _x[2], y = _y[2];
    final path = _paths[area]..moveTo(x[0], y[0]);
    for (var i = 1; i < count; i++) {
      path.lineTo(x[i], y[i]);
    }
    path.close();
  }

  /// Cuts polygon [from] at [level] into the next one, and returns how many
  /// corners are left.
  int _cut(int from, int count, double level, {required bool keepsAbove}) {
    final x = _x[from], y = _y[from], z = _z[from];
    final toX = _x[from + 1], toY = _y[from + 1], toZ = _z[from + 1];
    var kept = 0;
    for (var i = 0; i < count; i++) {
      final next = i + 1 == count ? 0 : i + 1;
      final isKept = (z[i] >= level) == keepsAbove;
      if (isKept) {
        toX[kept] = x[i];
        toY[kept] = y[i];
        toZ[kept] = z[i];
        kept++;
      }
      if (isKept != ((z[next] >= level) == keepsAbove)) {
        final t = _edgeFraction(z[i], z[next], level);
        toX[kept] = x[i] + (x[next] - x[i]) * t;
        toY[kept] = y[i] + (y[next] - y[i]) * t;
        toZ[kept] = level;
        kept++;
      }
    }
    return kept;
  }
}

/// What one row has of an area, from left to right, as one polygon.
///
/// Neighbouring cells share the piece of the edge between them, so they join
/// without it. That leaves a fraction of the corners to draw.
final class _Strip {
  _Strip(int columns) : _top = _Corners(columns), _bottom = _Corners(columns);

  /// The column that would go on with the strip, or -1 without one.
  int _next = -1;

  /// The corners along the top and along the bottom, both from the left.
  final _Corners _top, _bottom;

  void addWhole(
    Path path,
    int column,
    double left,
    double right,
    double top,
    double bottom,
  ) {
    if (!_goesOn(column, top, bottom)) {
      end(path);
      _top.add(left, top);
      _bottom.add(left, bottom);
    }
    _top.add(right, top);
    _bottom.add(right, bottom);
    _next = column + 1;
  }

  /// Adds the polygon of a cell, whose corners go round by the left edge up and
  /// by the right edge down.
  void addPart(
    Path path,
    int column,
    double left,
    double right,
    Float64List x,
    Float64List y,
    int count,
  ) {
    // The corners where it leaves the left edge and reaches the right one, and
    // the other way round.
    var upperLeft = -1, upperRight = -1, lowerRight = -1, lowerLeft = -1;
    for (var i = 0; i < count; i++) {
      final next = i + 1 == count ? 0 : i + 1;
      if (x[i] == left && x[next] != left) upperLeft = i;
      if (x[i] != left && x[next] == left) lowerLeft = next;
      if (x[i] != right && x[next] == right) upperRight = next;
      if (x[i] == right && x[next] != right) lowerRight = i;
    }
    if (upperLeft < 0 || !_goesOn(column, y[upperLeft], y[lowerLeft])) {
      end(path);
      if (upperLeft >= 0) {
        _top.add(x[upperLeft], y[upperLeft]);
        _bottom.add(x[lowerLeft], y[lowerLeft]);
      } else if (lowerRight >= 0) {
        _bottom.add(x[lowerRight], y[lowerRight]);
      }
    }
    // A polygon that does not touch an edge comes round to its other side there.
    final from = math.max(upperLeft >= 0 ? upperLeft : lowerRight, 0);
    final to = math.max(upperRight >= 0 ? upperRight : lowerLeft, 0);
    var i = from;
    do {
      i = i + 1 == count ? 0 : i + 1;
      _top.add(x[i], y[i]);
    } while (i != to);
    if (upperRight < 0) {
      end(path);
      return;
    }
    if (upperLeft >= 0) {
      i = lowerLeft;
      do {
        i = i == 0 ? count - 1 : i - 1;
        _bottom.add(x[i], y[i]);
      } while (i != lowerRight);
    }
    _next = column + 1;
  }

  /// Whether a piece that has the left edge of [column] from [top] to [bottom]
  /// joins this strip. Where a corner lies on a bound exactly, one cell can
  /// reach an edge that the other one only touches.
  bool _goesOn(int column, double top, double bottom) =>
      _next == column &&
      (_top.y[_top.count - 1] - top).abs() < 1e-6 &&
      (_bottom.y[_bottom.count - 1] - bottom).abs() < 1e-6;

  /// Puts the strip into [path].
  void end(Path path) {
    _next = -1;
    if (_top.count == 0) return;
    path.moveTo(_top.x[0], _top.y[0]);
    for (var i = 1; i < _top.count; i++) {
      path.lineTo(_top.x[i], _top.y[i]);
    }
    for (var i = _bottom.count - 1; i >= 0; i--) {
      path.lineTo(_bottom.x[i], _bottom.y[i]);
    }
    path.close();
    _top.count = _bottom.count = 0;
  }
}

/// Corners of a [_Strip]. A cell adds no more than eight to them.
final class _Corners {
  _Corners(int columns)
    : x = Float64List(columns * 8),
      y = Float64List(columns * 8);

  final Float64List x, y;
  int count = 0;

  /// Adds a corner, in place of the last one when that lies on the way.
  void add(double atX, double atY) {
    if (count > 1 && y[count - 1] == atY && y[count - 2] == atY) count--;
    x[count] = atX;
    y[count] = atY;
    count++;
  }
}
