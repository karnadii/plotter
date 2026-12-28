part of 'plot_series.dart';

/// A first-class region between two functions `y_upper(x)` and `y_lower(x)`.
///
/// Both bounds are expression strings evaluated by the plot's
/// [ExpressionParser] over a dense x grid. The renderer fills the polygon
/// traced by the upper curve left-to-right and the lower curve right-to-left,
/// producing the band `lower(x) <= y <= upper(x)` (between-curves shading).
/// Wherever either bound is undefined or non-finite the row is
/// dropped, so discontinuities become clean gaps rather than streaks.
///
/// The optional [xMin] / [xMax] are expression strings that clip the sampled
/// domain; when null the sampler spans the viewport (plus the usual overdraw).
/// Numeric literals (`'0'`, `'2*pi'`, `'a'` with a matching parameter) are all
/// supported through the parser of the plot.
///
/// The model is pure data: it carries no parser, canvas, or widget state.
/// Construction validates every expression string in every build mode using
/// throwing guards (Dart `assert`s are stripped in release builds).
final class RegionBetweenSeries extends PlotSeries {
  /// Expression for the upper bound `y_upper(x)`.
  ///
  /// Must be a non-empty string; evaluated with `x` bound to each grid column.
  final String upperExpression;

  /// Expression for the lower bound `y_lower(x)`.
  ///
  /// Must be a non-empty string; evaluated with `x` bound to each grid column.
  final String lowerExpression;

  /// Optional lower x-bound expression. When null, the sampler spans the
  /// viewport. Numeric literals short-circuit before parser evaluation.
  final String? xMin;

  /// Optional upper x-bound expression. When null, the sampler spans the
  /// viewport. Numeric literals short-circuit before parser evaluation.
  final String? xMax;

  /// Optional predicate expression evaluated with `x`; drops rows when non-positive or non-finite.
  final String? domainPredicate;

  /// Creates a between-curves region series.
  ///
  /// Throws [ArgumentError] when either bound expression is empty or blank;
  /// all styling and domain options mirror [PlotSeries].
  RegionBetweenSeries({
    required this.upperExpression,
    required this.lowerExpression,
    this.xMin,
    this.xMax,
    this.domainPredicate,
    super.id,
    super.visible,
    super.label,
    super.style,
    super.color,
    super.lineWidth,
    super.dashPattern,
    super.yAxis,
    super.showInLegend,
  }) {
    _validateRegionBetweenExpression(upperExpression, 'upperExpression');
    _validateRegionBetweenExpression(lowerExpression, 'lowerExpression');
  }

  /// Returns a copy with the given fields replaced.
  ///
  /// Nullable fields use a sentinel so `null` can be assigned explicitly to
  /// clear them; the constructor re-validates both bound expressions.
  RegionBetweenSeries copyWith({
    String? upperExpression,
    String? lowerExpression,
    String? xMin,
    bool clearXMin = false,
    String? xMax,
    bool clearXMax = false,
    String? domainPredicate,
    bool clearDomainPredicate = false,
    Object? id,
    bool clearId = false,
    bool? visible,
    String? label,
    bool clearLabel = false,
    SeriesStyle? style,
    bool clearStyle = false,
    Color? color,
    double? lineWidth,
    List<double>? dashPattern,
    YAxisSide? yAxis,
    bool? showInLegend,
  }) => RegionBetweenSeries(
    upperExpression: upperExpression ?? this.upperExpression,
    lowerExpression: lowerExpression ?? this.lowerExpression,
    xMin: clearXMin ? null : (xMin ?? this.xMin),
    xMax: clearXMax ? null : (xMax ?? this.xMax),
    domainPredicate: clearDomainPredicate
        ? null
        : (domainPredicate ?? this.domainPredicate),
    id: clearId ? null : (id ?? super.id),
    visible: visible ?? super.visible,
    label: clearLabel ? null : (label ?? this.label),
    style: clearStyle ? null : (style ?? this.style),
    color: color,
    lineWidth: lineWidth,
    dashPattern: dashPattern,
    yAxis: yAxis ?? this.yAxis,
    showInLegend: showInLegend ?? this.showInLegend,
  );

  /// Equatable identity: both bound expressions, the optional domain bounds,
  /// and the inherited [PlotSeries] fields.
  @override
  List<Object?> get props => [
    upperExpression,
    lowerExpression,
    xMin,
    xMax,
    domainPredicate,
    ...baseProps,
  ];
}

/// Throws [ArgumentError] when [expression] is empty or whitespace-only.
///
/// Kept as a top-level helper so the constructor validates in every build
/// mode (release builds strip `assert`) with the same message as the other
/// expression-backed series models.
void _validateRegionBetweenExpression(String expression, String name) {
  if (expression.trim().isEmpty) {
    throw ArgumentError.value(expression, name, 'must not be empty');
  }
}
