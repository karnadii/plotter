part of 'plot_series.dart';

/// A rectangle around a point.
///
/// The centre is a [PlotPoint] and the two side lengths are expressions, so the
/// rectangle can follow parameters:
/// `RectangleSeries(center: PlotPoint('a', 'b'), width: 'w', height: '2*w')`.
final class RectangleSeries extends ShapeSeries {
  /// Centre in data coordinates.
  final PlotPoint center;

  /// Full width in data units, as an expression (`'2'`, `'w'`). Must be
  /// strictly positive; a non-positive or non-finite value leaves the
  /// rectangle undefined, and it draws nothing.
  final String width;

  /// Full height in data units, as an expression. Must be strictly positive;
  /// see [width].
  final String height;

  /// How far the rectangle is turned counter-clockwise around its center, in
  /// radians, as an expression (`'pi/6'`).
  final String rotation;

  /// Whether the interior is filled.
  final bool filled;

  /// Creates a rectangle; throws [ArgumentError] for a non-finite fixed centre
  /// or a fixed side that is not strictly positive. A side that evaluates to a
  /// non-positive or non-finite number leaves the rectangle undefined (nothing
  /// is drawn).
  RectangleSeries({
    required this.center,
    required this.width,
    required this.height,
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
    _requireScalar(width, 'width', positive: true);
    _requireScalar(height, 'height', positive: true);
    _requireScalar(rotation, 'rotation');
  }

  /// Returns a copy with the given fields replaced; nullable base fields
  /// use a sentinel so `null` can be assigned explicitly.
  RectangleSeries copyWith({
    PlotPoint? center,
    String? width,
    String? height,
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
  }) => RectangleSeries(
    center: center ?? this.center,
    width: width ?? this.width,
    height: height ?? this.height,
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
  RectangleSeries transformedBy(PlotTransform transform, {Object? id}) =>
      copyWith(
        center: center.transformedBy(transform),
        width: _scaled(width, transform),
        height: _scaled(height, transform),
        rotation: _turned(rotation, transform),
        id: id,
      );

  /// Equatable identity: centre, both sides and fill plus the shared base
  /// fields.
  @override
  List<Object?> get props => [
    center,
    width,
    height,
    rotation,
    filled,
    ...baseProps,
  ];
}
