part of 'plot_series.dart';

/// A number line inequality displayed on a 1D axis.
///
/// Use [min] and [max] to define the bounds of the
/// segment. Both bounds are optional — supplying only one of them
/// produces an open ray (`x >= a` or `x <= b`); supplying both
/// produces a closed or open segment depending on [minInclusive] and
/// [maxInclusive]. At least one bound must be non-null.
///
/// [min], [max], and [yLevel] are
/// evaluated as scalar expressions (the parser's positional `x`
/// argument is `0.0`; reference parameters instead). [yLevel]
/// defaults to `'0'`, drawing the line on the X axis.
///
/// **Host-solved bounds:** algebraic inequality solving is out of
/// scope for plotter. When a host solver has
/// already solved an inequality like `x² - 4 ≤ 0 → [-2, 2]`, the easiest
/// path is to skip the parser entirely and pass the solved
/// numeric bounds via [NumberLineSeries.fromBounds].

final class NumberLineSeries extends PlotSeries {
  /// Lower-bound expression; `null` means unbounded below.
  final String? min;

  /// Whether the lower bound is inclusive (`<=`); `false` renders `<`.
  final bool minInclusive;

  /// Upper-bound expression; `null` means unbounded above.
  final String? max;

  /// Whether the upper bound is inclusive (`<=`); `false` renders `<`.
  final bool maxInclusive;

  /// Y-axis expression placing the line; defaults to `'0'` (the X axis).
  final String yLevel;

  /// Builds a number-line segment from bound expressions.
  /// At least one of [min] or [max] must be non-null.
  NumberLineSeries({
    this.min,
    this.minInclusive = false,
    this.max,
    this.maxInclusive = false,
    this.yLevel = '0',
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
    super.id,
    super.visible,
  }) : assert(
         min != null || max != null,
         'NumberLineSeries must have at least one bound',
       ) {
    if (min == null && max == null) {
      throw ArgumentError(
        'NumberLineSeries must have at least one bound '
        '(min or max).',
      );
    }
  }

  /// Constructs a [NumberLineSeries] from pre-solved numeric bounds
  /// — the host's escape hatch when algebraic inequality solving
  /// happens upstream of plotter. Wraps each bound in its decimal
  /// representation so the existing expression path still parses
  /// it.
  factory NumberLineSeries.fromBounds({
    double? min,
    double? max,
    bool minInclusive = false,
    bool maxInclusive = false,
    double yLevel = 0,
    String? label,
    SeriesStyle? style,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide yAxis = YAxisSide.left,
    bool showInLegend = true,
    Object? id,
    bool visible = true,
  }) {
    assert(
      min != null || max != null,
      'NumberLineSeries.fromBounds requires at least one of min or max',
    );
    if (min == null && max == null) {
      throw ArgumentError(
        'NumberLineSeries.fromBounds requires at least one of min or max.',
      );
    }
    // An inverted interval renders nothing — that is a caller bug,
    // not an empty interval.
    if (min != null && max != null && min > max) {
      throw ArgumentError.value(
        (min, max),
        'min/max',
        'min must not exceed max (got min=$min, max=$max)',
      );
    }
    // Non-finite doubles stringify to "Infinity"/"NaN", which parse as
    // unbound variables and silently produce NaN lines. Reject up front.
    if (min != null) {
      requireFinite(min, 'min');
    }
    if (max != null) {
      requireFinite(max, 'max');
    }
    requireFinite(yLevel, 'yLevel');
    return NumberLineSeries(
      min: min?.toString(),
      minInclusive: minInclusive,
      max: max?.toString(),
      maxInclusive: maxInclusive,
      yLevel: yLevel.toString(),
      label: label,
      style: style,
      color: color,
      lineWidth: lineWidth,
      dashPattern: dashPattern,
      yAxis: yAxis,
      showInLegend: showInLegend,
      id: id,
      visible: visible,
    );
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; the constructor re-validates the at-least-one-bound
  /// invariant.
  NumberLineSeries copyWith({
    String? min,
    bool clearMin = false,
    bool? minInclusive,
    String? max,
    bool clearMax = false,
    bool? maxInclusive,
    String? yLevel,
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
  }) => NumberLineSeries(
    min: clearMin ? null : (min ?? this.min),
    minInclusive: minInclusive ?? this.minInclusive,
    max: clearMax ? null : (max ?? this.max),
    maxInclusive: maxInclusive ?? this.maxInclusive,
    yLevel: yLevel ?? this.yLevel,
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

  /// Equatable value-identity fields for [NumberLineSeries].
  @override
  List<Object?> get props => [
    min,
    minInclusive,
    max,
    maxInclusive,
    yLevel,
    ...baseProps,
  ];

  /// Renders a human-readable inequality like `'a <= x <= b'`, `'x >= a'`, or `'x <= b'`.
  @override
  String defaultLabel(int index) {
    if (min != null && max != null) {
      final op1 = minInclusive ? '<=' : '<';
      final op2 = maxInclusive ? '<=' : '<';
      return '$min $op1 x $op2 $max';
    } else if (min != null) {
      final op = minInclusive ? '>=' : '>';
      return 'x $op $min';
    } else {
      final op = maxInclusive ? '<=' : '<';
      return 'x $op $max';
    }
  }
}
