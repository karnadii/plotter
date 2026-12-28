import 'dart:ui';

/// Builds the path of a line that can have far more points than the canvas has
/// pixels.
///
/// Points that follow each other within half a pixel from left to right become
/// the first, the lowest, the highest and the last of them. The line covers the
/// same pixels, and the engine does not have to stroke a hundred thousand
/// pieces of it in every frame.
final class DenseLineBuilder {
  /// Creates a builder for a canvas from [left] to [right].
  ///
  /// Points beyond them are joined as well, however far apart they are.
  DenseLineBuilder({
    this.left = double.negativeInfinity,
    this.right = double.infinity,
  });

  static const double _columnWidth = 0.5;

  /// The part of the canvas in which the line has to be exact.
  final double left, right;

  /// The line so far. Call [endPiece] before you use it.
  final Path path = Path();

  /// Columns count from here, so that they move with the line and it does not
  /// flicker while the view is dragged.
  double? _origin;

  var _isDown = false;
  var _column = 0.0;
  var _count = 0;
  var _lowest = Offset.zero, _highest = Offset.zero, _last = Offset.zero;
  var _lowestAt = 0, _highestAt = 0;

  /// Goes on to [x] and [y].
  void add(double x, double y) {
    final column = x < left
        ? double.negativeInfinity
        : x > right
        ? double.infinity
        : ((x - (_origin ??= x)) / _columnWidth).floorToDouble();
    if (_isDown && column == _column) {
      _last = Offset(x, y);
      if (y > _lowest.dy) {
        _lowest = _last;
        _lowestAt = _count;
      }
      if (y < _highest.dy) {
        _highest = _last;
        _highestAt = _count;
      }
      _count++;
      return;
    }
    _endColumn();
    if (_isDown) {
      path.lineTo(x, y);
    } else {
      path.moveTo(x, y);
      _isDown = true;
    }
    _column = column;
    _lowest = _highest = _last = Offset(x, y);
    _lowestAt = _highestAt = 0;
    _count = 1;
  }

  void _endColumn() {
    // The first point is in the path already.
    final end = _count - 1;
    void addBetween(int at, Offset point) {
      if (at > 0 && at < end) path.lineTo(point.dx, point.dy);
    }

    if (_lowestAt < _highestAt) {
      addBetween(_lowestAt, _lowest);
      addBetween(_highestAt, _highest);
    } else {
      addBetween(_highestAt, _highest);
      addBetween(_lowestAt, _lowest);
    }
    if (end > 0) path.lineTo(_last.dx, _last.dy);
    _count = 0;
  }

  /// Lifts the pen, at a gap and at the end.
  void endPiece() {
    _endColumn();
    _isDown = false;
  }
}
