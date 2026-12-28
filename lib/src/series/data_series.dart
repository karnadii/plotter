part of 'plot_series.dart';

/// Immutable affine transform for explicit [DataSeries] vertices.
///
/// Coordinates are transformed in data space: scale around [origin], rotate
/// counter-clockwise around [origin], then apply [translation]. Keeping this
/// independent from canvas space makes transformed geometry participate in
/// auto-fit and behave consistently at every viewport size.
final class DataSeriesTransform extends Equatable {
  /// Creates a data-space transform. The defaults form the identity transform.
  const DataSeriesTransform({
    this.origin = Offset.zero,
    this.translation = Offset.zero,
    this.rotation = 0,
    this.scale = const Offset(1, 1),
  });

  /// Pivot used by [scale] and [rotation], in data coordinates.
  final Offset origin;

  /// Translation applied last, in data coordinates.
  final Offset translation;

  /// Counter-clockwise rotation in radians.
  final double rotation;

  /// Independent X/Y scale factors.
  final Offset scale;

  /// Whether this transform leaves every point unchanged.
  bool get isIdentity =>
      origin == Offset.zero &&
      translation == Offset.zero &&
      rotation == 0 &&
      scale == const Offset(1, 1);

  /// Applies this transform to one data-space [point].
  Offset apply(Offset point) {
    if (isIdentity) return point;
    final relative = point - origin;
    final scaled = Offset(relative.dx * scale.dx, relative.dy * scale.dy);
    final cosine = cos(rotation);
    final sine = sin(rotation);
    final rotated = Offset(
      scaled.dx * cosine - scaled.dy * sine,
      scaled.dx * sine + scaled.dy * cosine,
    );
    return origin + rotated + translation;
  }

  /// Applies this transform to [points], returning an unmodifiable
  /// list in both lanes.
  ///
  /// Identity returns an unmodifiable *view-copy* of the caller's list
  /// (no aliasing): downstream stages (sampling cache, renderers) may
  /// retain the result indefinitely, and a caller-side mutation must
  /// never corrupt a sampled frame. Non-identity returns an
  /// unmodifiable transformed copy.
  List<Offset> applyAll(List<Offset> points) =>
      List<Offset>.unmodifiable(isIdentity ? points : points.map(apply));

  @override
  List<Object?> get props => [origin, translation, rotation, scale];
}

/// A discrete set of explicit (x, y) coordinates.
///
/// Use this for plotting raw data from arrays, scatter plots,
/// line graphs, or filled polygons.
final class DataSeries extends PlotSeries {
  /// The (x, y) points in data coordinates.
  ///
  /// A point with a NaN coordinate is a missing value: it isn't drawn, and the
  /// line has a gap there.
  final List<Offset> data;

  /// Whether to render each point as a visible marker.
  final bool showPoints;

  /// Whether to connect consecutive points with a line segment.
  final bool showLines;

  /// Whether to fill the closed polygon formed by the points.
  final bool filled;

  /// Whether to close the connected outline independently from polygon fill.
  final bool closed;

  /// Data-space transform applied before sampling, auto-fit, and rendering.
  final DataSeriesTransform transform;

  /// A condition on `x`; the points where it doesn't hold are missing values.
  final String? domainPredicate;

  /// Creates a series from an explicit list of (x, y) coordinates.
  ///
  /// Throws an [ArgumentError] when a point is infinite.
  DataSeries({
    required this.data,
    this.showPoints = true,
    this.showLines = false,
    this.filled = false,
    this.closed = false,
    this.transform = const DataSeriesTransform(),
    this.domainPredicate,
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
    for (var i = 0; i < data.length; i++) {
      final point = data[i];
      if (point.isInfinite) {
        throw ArgumentError.value(point, 'data[$i]', 'must not be infinite');
      }
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field.
  ///
  /// [transform] is carried by reference like every other field —
  /// [DataSeriesTransform.applyAll] never mutates its input, so
  /// sharing the transform is safe.
  DataSeries copyWith({
    List<Offset>? data,
    bool? showPoints,
    bool? showLines,
    bool? filled,
    bool? closed,
    DataSeriesTransform? transform,
    String? label,
    bool clearLabel = false,
    SeriesStyle? style,
    bool clearStyle = false,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide? yAxis,
    bool? showInLegend,
    String? domainPredicate,
    bool clearDomainPredicate = false,
    Object? id,
    bool clearId = false,
    bool? visible,
  }) => DataSeries(
    data: data ?? this.data,
    showPoints: showPoints ?? this.showPoints,
    showLines: showLines ?? this.showLines,
    filled: filled ?? this.filled,
    closed: closed ?? this.closed,
    transform: transform ?? this.transform,
    label: clearLabel ? null : (label ?? this.label),
    style: clearStyle ? null : (style ?? this.style),
    color: color,
    lineWidth: lineWidth,
    dashPattern: dashPattern,
    yAxis: yAxis ?? this.yAxis,
    showInLegend: showInLegend ?? this.showInLegend,
    domainPredicate: clearDomainPredicate
        ? null
        : (domainPredicate ?? this.domainPredicate),
    id: clearId ? null : (id ?? this.id),
    visible: visible ?? this.visible,
  );

  @override
  DataSeries transformedBy(PlotTransform transform, {Object? id}) => copyWith(
    data: [for (final p in data) transform.apply(this.transform.apply(p))],
    transform: const DataSeriesTransform(),
    id: id,
  );

  /// Equatable identity: everything that affects render output.
  @override
  List<Object?> get props => [
    data,
    showPoints,
    showLines,
    filled,
    closed,
    transform,
    domainPredicate,
    ...baseProps,
  ];
}
