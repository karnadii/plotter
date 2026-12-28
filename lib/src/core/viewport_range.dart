import 'package:equatable/equatable.dart';

/// Inclusive `[min, max]` world range derived from viewport bounds and pan/zoom.
final class ViewportRange extends Equatable {
  /// Lower bound of the visible range.
  final double min;

  /// Upper bound of the visible range.
  final double max;

  /// `const` constructor. [min] must be <= [max] (asserted).
  const ViewportRange(this.min, this.max)
    : assert(min <= max, 'ViewportRange: min ($min) must be <= max ($max)');

  /// Width of the range (`max - min`). Useful for tick-spacing math.
  double get range => max - min;

  @override
  List<Object?> get props => [min, max];
}
