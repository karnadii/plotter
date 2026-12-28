part of 'plot_series.dart';

/// An ellipse around a point.
///
/// The centre is a [PlotPoint] and the two radii are expressions, so the
/// ellipse can follow parameters:
/// `EllipseSeries(center: PlotPoint('a', 'b'), radiusX: 'r', radiusY: '2*r')`.
/// It is drawn from its exact shape, at any zoom.
final class EllipseSeries extends ShapeSeries {
  /// Centre in data coordinates.
  final PlotPoint center;

  /// Horizontal radius in data units, as an expression (`'2'`, `'r'`). Must be
  /// strictly positive; a non-positive or non-finite value leaves the ellipse
  /// undefined, and it draws nothing.
  final String radiusX;

  /// Vertical radius in data units, as an expression. Must be strictly
  /// positive; see [radiusX].
  final String radiusY;

  /// How far the ellipse is turned counter-clockwise around its center, in
  /// radians, as an expression (`'pi/6'`).
  final String rotation;

  /// Whether the interior is filled.
  final bool filled;

  /// Creates an ellipse; throws [ArgumentError] for a non-finite fixed centre
  /// or a fixed radius that is not strictly positive. A radius that evaluates
  /// to a non-positive or non-finite number leaves the ellipse undefined
  /// (nothing is drawn).
  EllipseSeries({
    required this.center,
    required this.radiusX,
    required this.radiusY,
    this.rotation = '0',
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
    _requireFinitePoint(center, 'center');
    _requireScalar(radiusX, 'radiusX', positive: true);
    _requireScalar(radiusY, 'radiusY', positive: true);
    _requireScalar(rotation, 'rotation');
  }

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  EllipseSeries copyWith({
    PlotPoint? center,
    String? radiusX,
    String? radiusY,
    String? rotation,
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
  }) => EllipseSeries(
    center: center ?? this.center,
    radiusX: radiusX ?? this.radiusX,
    radiusY: radiusY ?? this.radiusY,
    rotation: rotation ?? this.rotation,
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
  EllipseSeries transformedBy(PlotTransform transform, {Object? id}) =>
      copyWith(
        center: center.transformedBy(transform),
        radiusX: _scaled(radiusX, transform),
        radiusY: _scaled(radiusY, transform),
        rotation: _turned(rotation, transform),
        id: id,
      );

  /// Equatable identity: every field of the ellipse plus the shared base
  /// fields.
  @override
  List<Object?> get props => [
    center,
    radiusX,
    radiusY,
    rotation,
    filled,
    ...baseProps,
  ];
}
