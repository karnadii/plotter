import 'dart:math' as math;

/// The stretch of one axis that a view has to show.
///
/// Everything is kept in canvas distances: on a log axis a [FitSpan] holds
/// decades, so that padding and centers come out even on the screen.
final class FitSpan {
  /// Creates an empty span of a linear or a log axis.
  FitSpan({required this.isLog});

  /// Whether the axis is logarithmic.
  final bool isLog;

  double _min = double.infinity;
  double _max = double.negativeInfinity;

  /// Whether nothing was added.
  bool get isEmpty => _min > _max;

  /// Whether it holds one value, or none.
  bool get isFlat => _min >= _max;

  /// Position of [value] on the axis. Not finite when it has none, such as 0
  /// on a log axis.
  double position(double value) =>
      isLog ? (value > 0 ? math.log(value) / math.ln10 : double.nan) : value;

  /// Value at [position] of the axis.
  double valueAt(double position) =>
      isLog ? math.pow(10, position).toDouble() : position;

  /// Widens the span to hold [value]. Ignores a value without a position.
  void add(double value) => addPosition(position(value));

  /// Widens the span to hold what is at [position].
  void addPosition(double position) {
    if (!position.isFinite) return;
    _min = math.min(_min, position);
    _max = math.max(_max, position);
  }

  /// Widens the span to hold [other], an axis of the same kind.
  void addSpan(FitSpan other) {
    addPosition(other._min);
    addPosition(other._max);
  }

  /// A new span that holds this one and [other], an axis of the same kind.
  FitSpan joined(FitSpan other) => FitSpan(isLog: isLog)
    ..addSpan(this)
    ..addSpan(other);

  /// Whether the start of this span lies before the one of [other].
  bool startsBefore(FitSpan other) => _min < other._min;

  /// Whether the end of this span lies after the one of [other].
  bool endsAfter(FitSpan other) => _max > other._max;

  /// Cuts off what lies more than one length of [other] outside of it.
  void limitTo(FitSpan other) {
    if (isEmpty || other.isFlat) return;
    final length = other._max - other._min;
    _min = math.max(_min, other._min - length);
    _max = math.min(_max, other._max + length);
  }

  /// The smallest and the largest value.
  ({double min, double max}) get range =>
      (min: valueAt(_min), max: valueAt(_max));

  /// The smallest and largest value, with room [before] and [after] them, each
  /// a share of the length.
  ({double min, double max}) padded(double before, double after) {
    final length = _max - _min;
    if (length > 0) {
      return (
        min: valueAt(_min - length * before),
        max: valueAt(_max + length * after),
      );
    }
    // Next to a large number one unit is less than a double can tell apart.
    final pad = math.max(1.0, isLog ? 0 : _min.abs() * 1e-6);
    return (min: valueAt(_min - pad), max: valueAt(_max + pad));
  }
}
