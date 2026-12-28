part of 'plot_series.dart';

/// A single vector (arrow) anchored at [origin] with displacement ([dx], [dy]).
///
/// Both [origin] (via [PlotPoint]) and the displacement expressions [dx] / [dy]
/// can be fixed numbers (via [VectorItem.at]) or expressions depending on
/// plot parameters (`VectorItem(origin: PlotPoint('a', 'b'), dx: '2*a', dy: '1')`).
final class VectorItem extends Equatable {
  /// Tail position of the arrow in data coordinates.
  final PlotPoint origin;

  /// Horizontal displacement in data units, as an expression (`'1'`, `'cos(t)'`).
  final String dx;

  /// Vertical displacement in data units, as an expression (`'1'`, `'sin(t)'`).
  final String dy;

  /// Creates a vector anchored at [origin] with displacement ([dx], [dy]).
  ///
  /// Throws [ArgumentError] when a fixed coordinate or literal displacement is
  /// non-finite, or when an expression is empty.
  VectorItem({required this.origin, required this.dx, required this.dy}) {
    _requireFinitePoint(origin, 'origin');
    _requireScalar(dx, 'dx');
    _requireScalar(dy, 'dy');
  }

  /// Creates a vector from fixed numeric coordinates at ([x], [y]) pointing in
  /// direction ([dx], [dy]).
  ///
  /// Throws [ArgumentError] when any component is non-finite.
  factory VectorItem.at({
    required double x,
    required double y,
    required double dx,
    required double dy,
  }) {
    requireFinite(x, 'x');
    requireFinite(y, 'y');
    requireFinite(dx, 'dx');
    requireFinite(dy, 'dy');
    return VectorItem(origin: PlotPoint.at(x, y), dx: '$dx', dy: '$dy');
  }

  /// The horizontal displacement when [dx] is a plain number; `null` when it
  /// requires expression evaluation.
  double? get dxLiteral => PlotPoint.literalOf(dx);

  /// The vertical displacement when [dy] is a plain number; `null` when it
  /// requires expression evaluation.
  double? get dyLiteral => PlotPoint.literalOf(dy);

  /// Both displacement components as an [Offset] when neither requires
  /// expression evaluation; otherwise `null`.
  Offset? get literalDelta {
    final lx = dxLiteral;
    final ly = dyLiteral;
    return lx == null || ly == null ? null : Offset(lx, ly);
  }

  /// Returns a copy with selected fields replaced and re-validates all inputs.
  VectorItem copyWith({PlotPoint? origin, String? dx, String? dy}) =>
      VectorItem(
        origin: origin ?? this.origin,
        dx: dx ?? this.dx,
        dy: dy ?? this.dy,
      );

  /// This vector after [transform]. Its components turn along but don't move.
  VectorItem transformedBy(PlotTransform transform) {
    final way = PlotPoint(dx, dy).transformedBy(
      transform.then(.translation(-transform.apply(ui.Offset.zero))),
    );
    return copyWith(
      origin: origin.transformedBy(transform),
      dx: way.x,
      dy: way.y,
    );
  }

  /// Equatable props: origin and displacement components (comparing numeric
  /// literals by number when available).
  @override
  List<Object?> get props => [origin, dxLiteral ?? dx, dyLiteral ?? dy];
}

/// A series of discrete vectors (arrows) with fixed or parameter-driven origins
/// and displacements.
final class VectorSeries extends PlotSeries {
  /// The list of vectors to render.
  final List<VectorItem> vectors;

  /// The length of the arrowhead (in logical pixels).
  final double arrowLength;

  /// Creates a vector series from a list of [VectorItem]s with optional styling.
  ///
  /// Throws [ArgumentError] when [arrowLength] is non-positive/non-finite
  /// or any vector has non-finite literals or empty expressions.
  VectorSeries({
    required this.vectors,
    this.arrowLength = 8.0,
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
    if (!arrowLength.isFinite || arrowLength <= 0) {
      throw ArgumentError.value(
        arrowLength,
        'arrowLength',
        'must be finite and positive',
      );
    }
    for (final vector in vectors) {
      _requireFinitePoint(vector.origin, 'origin');
      _requireScalar(vector.dx, 'dx');
      _requireScalar(vector.dy, 'dy');
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates the arrow length and every
  /// vector component.
  VectorSeries copyWith({
    List<VectorItem>? vectors,
    double? arrowLength,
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
  }) => VectorSeries(
    vectors: vectors ?? this.vectors,
    arrowLength: arrowLength ?? this.arrowLength,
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
  VectorSeries transformedBy(PlotTransform transform, {Object? id}) => copyWith(
    vectors: [for (final vector in vectors) vector.transformedBy(transform)],
    id: id,
  );

  /// Equatable props including vector list and inherited series options.
  @override
  List<Object?> get props => [vectors, arrowLength, ...baseProps];
}
