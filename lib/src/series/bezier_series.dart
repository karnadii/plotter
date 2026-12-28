part of 'plot_series.dart';

/// A Bézier curve, or a chain of them, through its control points.
///
/// The curve starts at the first of [points] and ends at the last. The points in
/// between pull it towards them. With the usual [degree] of 3 a piece has two of
/// those, and a chain has more pieces: each starts where the one before ends,
/// so two pieces take seven points.
///
/// ```dart
/// BezierSeries(
///   points: const [
///     PlotPoint.at(0, 0), // the start
///     PlotPoint.at(1, 3),
///     PlotPoint.at(3, 3),
///     PlotPoint.at(4, 0), // the end
///   ],
/// );
/// ```
///
/// The control points are [PlotPoint]s, so the curve can follow parameters.
/// [PlotGeometry.smoothCurve] finds them for a line drawn by hand.
final class BezierSeries extends ShapeSeries {
  /// The control points of all pieces, in order: one more than a multiple of
  /// [degree].
  final List<PlotPoint> points;

  /// The degree of every piece: 3 for a cubic curve, 2 for a quadratic one with
  /// a single control point between its ends.
  final int degree;

  /// Whether the area is filled. An open curve is closed with a straight line for
  /// that.
  final bool filled;

  /// Creates a Bézier curve. Throws [ArgumentError] for a [degree] below 1, a
  /// number of [points] that doesn't fit it, or a fixed point that is not finite.
  /// If a point evaluates to a number that is not finite, the curve is undefined
  /// and draws nothing.
  BezierSeries({
    required this.points,
    this.degree = 3,
    this.filled = false,
    super.showLabel,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  }) {
    if (degree < 1) {
      throw ArgumentError.value(degree, 'degree', 'must be at least 1');
    }
    if (points.length <= degree || (points.length - 1) % degree != 0) {
      throw ArgumentError.value(
        points.length,
        'points.length',
        'must be one more than a multiple of the degree $degree, '
            'such as ${degree + 1} or ${2 * degree + 1}',
      );
    }
    for (var i = 0; i < points.length; i++) {
      _requireFinitePoint(points[i], 'points[$i]');
    }
  }

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  BezierSeries copyWith({
    List<PlotPoint>? points,
    int? degree,
    bool? filled,
    bool? showLabel,
    String? label,
    bool clearLabel = false,
    SeriesStyle? style,
    bool clearStyle = false,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide? yAxis,
    bool? showInLegend,
    Object? id,
    bool clearId = false,
    bool? visible,
  }) => BezierSeries(
    points: points ?? this.points,
    degree: degree ?? this.degree,
    filled: filled ?? this.filled,
    showLabel: showLabel ?? this.showLabel,
    label: clearLabel ? null : (label ?? this.label),
    style: clearStyle ? null : (style ?? this.style),
    color: color,
    lineWidth: lineWidth,
    dashPattern: dashPattern,
    yAxis: yAxis ?? this.yAxis,
    showInLegend: showInLegend ?? this.showInLegend,
    id: clearId ? null : (id ?? this.id),
    visible: visible ?? this.visible,
  );

  @override
  BezierSeries transformedBy(PlotTransform transform, {Object? id}) => copyWith(
    points: [for (final p in points) p.transformedBy(transform)],
    id: id,
  );

  /// Equatable identity: points, degree and filled plus the shared base fields.
  @override
  List<Object?> get props => [points, degree, filled, ...baseProps];
}
