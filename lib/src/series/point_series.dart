part of 'plot_series.dart';

/// A discrete point (or dot) at [position].
///
/// Both coordinates of [position] can be fixed numbers (`PlotPoint.at`) or
/// scalar expressions depending on plot parameters (`PlotPoint('a', '2*a')`).

final class PointSeries extends PlotSeries {
  /// World-space coordinates of the point.
  final PlotPoint position;

  /// Whether to draw a label next to the marker. The text comes from [label],
  /// falling back to [defaultLabel] when no explicit label was supplied.
  final bool showLabel;

  /// Which side of the marker the label is drawn on.
  final LabelAnchor labelAnchor;

  /// Optional drag constraint. `null` means the point is static; a non-null
  /// mode makes [toDraggablePoint] produce a descriptor for the existing
  /// `Plot.draggablePoints` interaction layer.
  final DragMode? dragMode;

  /// Name of the plot parameter that drives [position]'s x coordinate while dragging.
  /// Required by [toDraggablePoint] when [dragMode] is non-null.
  final String? xParam;

  /// Name of the plot parameter that drives [position]'s y coordinate while dragging.
  /// Required by [toDraggablePoint] when [dragMode] is non-null.
  final String? yParam;

  /// Optional predicate expression evaluated with `x` bound to the sampled x coordinate.
  final String? domainPredicate;

  /// Creates a discrete point series that draws a dot at the evaluated [position].
  ///
  /// Throws [ArgumentError] when either coordinate expression is empty or fixed non-finite.
  PointSeries({
    required this.position,
    this.showLabel = false,
    this.labelAnchor = LabelAnchor.above,
    this.dragMode,
    this.xParam,
    this.yParam,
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
    _requireFinitePoint(position, 'position');
    if (position.x.trim().isEmpty) {
      throw ArgumentError.value(position, 'position.x', 'must not be empty');
    }
    if (position.y.trim().isEmpty) {
      throw ArgumentError.value(position, 'position.y', 'must not be empty');
    }
  }

  /// Builds the interaction descriptor for this point, or `null` when the
  /// point is static. Hosts can add the result to `Plot.draggablePoints` to
  /// make the point draggable without plotter growing an editor UI.
  ///
  /// Throws [ArgumentError] when a drag mode is set but either parameter name
  /// is missing: dragging cannot update an unnamed parameter.
  DraggablePoint? toDraggablePoint() {
    if (dragMode == null) return null;
    if (xParam == null || yParam == null) {
      throw ArgumentError(
        'PointSeries.toDraggablePoint requires xParam and yParam when dragMode is set',
      );
    }
    return DraggablePoint(
      xParam: xParam!,
      yParam: yParam!,
      color: style?.color,
      radius: style?.pointRadius ?? 10.0,
      dragMode: dragMode!,
      labelAnchor: labelAnchor,
      label: label,
    );
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates [position].
  PointSeries copyWith({
    PlotPoint? position,
    bool? showLabel,
    LabelAnchor? labelAnchor,
    DragMode? dragMode,
    bool clearDragMode = false,
    String? xParam,
    bool clearXParam = false,
    String? yParam,
    bool clearYParam = false,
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
  }) => PointSeries(
    position: position ?? this.position,
    showLabel: showLabel ?? this.showLabel,
    labelAnchor: labelAnchor ?? this.labelAnchor,
    dragMode: clearDragMode ? null : (dragMode ?? this.dragMode),
    xParam: clearXParam ? null : (xParam ?? this.xParam),
    yParam: clearYParam ? null : (yParam ?? this.yParam),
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
  PointSeries transformedBy(PlotTransform transform, {Object? id}) =>
      copyWith(position: position.transformedBy(transform), id: id);

  /// Equatable fields: all configuration that affects rendering or identity.
  @override
  List<Object?> get props => [
    position,
    showLabel,
    labelAnchor,
    dragMode,
    xParam,
    yParam,
    domainPredicate,
    ...baseProps,
  ];

  /// Default legend label: the `(x, y)` coordinate string.
  @override
  String defaultLabel(int index) => '(${position.x}, ${position.y})';
}
