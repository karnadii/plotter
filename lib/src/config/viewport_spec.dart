import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// The part of the plane that a plot shows before anyone pans or zooms.
///
/// A bound that is left out follows the series:
///
/// ```dart
/// const ViewportSpec();                          // fits both axes
/// const ViewportSpec(xMin: 0, xMax: 24);         // fits the y axis
/// const ViewportSpec(yMin: 0);                   // starts the y axis at 0
/// const ViewportSpec(xMin: 0, xMax: 5, yMin: 0, yMax: 5);
/// ```
///
/// [PanZoom] holds what the user moved since then.
final class ViewportSpec extends Equatable {
  /// Creates a view with the given bounds and fits the others to the series.
  const ViewportSpec({
    double? xMin,
    double? xMax,
    double? yMin,
    double? yMax,
    this.lockAspectRatio,
  }) : assert(
         xMin == null || xMax == null || xMin < xMax,
         'xMin must be less than xMax',
       ),
       assert(
         yMin == null || yMax == null || yMin < yMax,
         'yMin must be less than yMax',
       ),
       _xMin = xMin,
       _xMax = xMax,
       _yMin = yMin,
       _yMax = yMax;

  /// Creates a view from -[range] to [range] on both axes.
  const ViewportSpec.square(double range, {this.lockAspectRatio})
    : assert(range > 0, 'range must be positive'),
      _xMin = -range,
      _xMax = range,
      _yMin = -range,
      _yMax = range;

  final double? _xMin;
  final double? _xMax;
  final double? _yMin;
  final double? _yMax;

  /// The smallest x in view. Until a left out bound is fitted, the view is the
  /// one from -10 to 10.
  double get xMin => _low(_xMin, _xMax);

  /// The largest x in view.
  double get xMax => _high(_xMin, _xMax);

  /// The smallest y in view.
  double get yMin => _low(_yMin, _yMax);

  /// The largest y in view.
  double get yMax => _high(_yMin, _yMax);

  /// Whether one unit is equally long on both axes, so that circles are round.
  ///
  /// Null, the default, decides by the series. Shapes and curves around the
  /// origin get equal units, and data fills the plot. A log axis never does.
  final bool? lockAspectRatio;

  /// Whether [xMin] follows the series.
  bool get fitsXMin => _xMin == null;

  /// Whether [xMax] follows the series.
  bool get fitsXMax => _xMax == null;

  /// Whether [yMin] follows the series.
  bool get fitsYMin => _yMin == null;

  /// Whether [yMax] follows the series.
  bool get fitsYMax => _yMax == null;

  /// Whether both ends of the x axis follow the series.
  bool get fitsX => fitsXMin && fitsXMax;

  /// Whether both ends of the y axis follow the series.
  bool get fitsY => fitsYMin && fitsYMax;

  /// Whether any bound follows the series.
  bool get isFitted => fitsXMin || fitsXMax || fitsYMin || fitsYMax;

  static double _low(double? min, double? max) =>
      min ?? (max == null ? -10 : math.min(-10, max - 20));

  static double _high(double? min, double? max) =>
      max ?? (min == null ? 10 : math.max(10, min + 20));

  /// Returns a copy with the given fields replaced.
  ViewportSpec copyWith({
    double? xMin,
    double? xMax,
    double? yMin,
    double? yMax,
    bool? lockAspectRatio,
  }) => ViewportSpec(
    xMin: xMin ?? _xMin,
    xMax: xMax ?? _xMax,
    yMin: yMin ?? _yMin,
    yMax: yMax ?? _yMax,
    lockAspectRatio: lockAspectRatio ?? this.lockAspectRatio,
  );

  @override
  List<Object?> get props => [_xMin, _xMax, _yMin, _yMax, lockAspectRatio];
}
