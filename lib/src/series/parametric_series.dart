part of 'plot_series.dart';

/// A (x(t), y(t)) parametric curve.
///
/// The renderer walks `t` from [tMin] to [tMax] (default
/// `0..2π`) and evaluates [xExpressions] / [yExpressions] at each
/// step. Use this for things like circles, Lissajous figures, and
/// epitrochoids where the relation between x and y is not a
/// function of x alone.
///
/// In the expressions, both `t` and `theta` are accepted as aliases for the
/// sweep parameter.
///
/// Use [ParametricSeries.family] for pre-expanded lists of equal length;
/// the i-th pair forms the i-th sub-curve.

final class ParametricSeries extends PlotSeries {
  /// One or more pre-expanded x expressions. Length must equal
  /// [yExpressions].
  final List<String> xExpressions;

  /// One or more pre-expanded y expressions. Length must equal
  /// [xExpressions].
  final List<String> yExpressions;

  /// Lower bound for the parameter `t` (expression string, default `0`).
  final String tMin;

  /// Upper bound for the parameter `t` (expression string, default `2 * pi`).
  final String tMax;

  /// Name of the sweep parameter used in [xExpressions] / [yExpressions].
  ///
  /// Defaults to `t`. `theta` and `x` are always accepted as aliases by the
  /// default parser. Any other simple identifier is rewritten to the internal
  /// sweep variable before sampling, so callers can use custom parameter names
  /// such as `u` or `phi`.
  final String variable;

  /// Optional predicate expression evaluated with the sweep parameter.
  final String? domainPredicate;

  /// Creates a single parametric `(x(t), y(t))` curve.
  ParametricSeries({
    required String xExpression,
    required String yExpression,
    this.tMin = '0',
    this.tMax = '2 * pi',
    this.variable = 't',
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
  }) : xExpressions = [xExpression],
       yExpressions = [yExpression] {
    if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(variable)) {
      throw ArgumentError.value(
        variable,
        'variable',
        'must be a simple identifier',
      );
    }
  }

  /// Creates a parametric `(x(t), y(t))` family series from matching lists of x/y expressions.
  ParametricSeries.family({
    required this.xExpressions,
    required this.yExpressions,
    this.tMin = '0',
    this.tMax = '2 * pi',
    this.variable = 't',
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
  }) : assert(
         xExpressions.isNotEmpty && yExpressions.isNotEmpty,
         'ParametricSeries.family: both `xExpressions` and `yExpressions` must contain at least one entry.',
       ),
       assert(
         xExpressions.length == yExpressions.length,
         'ParametricSeries.family: `xExpressions` and `yExpressions` must have the same length.',
       ) {
    if (xExpressions.isEmpty || yExpressions.isEmpty) {
      throw ArgumentError(
        'ParametricSeries.family: both `xExpressions` and `yExpressions` '
        'must contain at least one entry.',
      );
    }
    if (xExpressions.length != yExpressions.length) {
      throw ArgumentError(
        'ParametricSeries.family: `xExpressions` and `yExpressions` must '
        'have the same length (got ${xExpressions.length} and '
        '${yExpressions.length}).',
      );
    }
    if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(variable)) {
      throw ArgumentError.value(
        variable,
        'variable',
        'must be a simple identifier',
      );
    }
  }

  /// Returns a copy with the given fields replaced. Pass `clear<Field>: true` to explicitly clear a nullable field; `color`/`lineWidth`/`dashPattern` merge into [style] per
  /// the constructor's shortcut rule.
  ParametricSeries copyWith({
    List<String>? xExpressions,
    List<String>? yExpressions,
    String? tMin,
    String? tMax,
    String? variable,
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
  }) => ParametricSeries.family(
    xExpressions: xExpressions ?? this.xExpressions,
    yExpressions: yExpressions ?? this.yExpressions,
    tMin: tMin ?? this.tMin,
    tMax: tMax ?? this.tMax,
    variable: variable ?? this.variable,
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

  /// Equatable fields: all configuration that affects rendering or identity.
  @override
  List<Object?> get props => [
    xExpressions,
    yExpressions,
    tMin,
    tMax,
    variable,
    domainPredicate,
    ...baseProps,
  ];

  /// Default legend label for the index-th sub-curve: `(x, y)` form, or
  /// a truncated form with ellipsis when there are multiple sub-curves.
  /// Uses the index-th pair when it exists so legend entries differ.
  @override
  String defaultLabel(int index) {
    if (xExpressions.length == 1 && yExpressions.length == 1) {
      return '(${xExpressions.first}, ${yExpressions.first})';
    }
    if (index >= 0 && index < xExpressions.length) {
      return '(${xExpressions[index]}, ${yExpressions[index]})…';
    }
    return '(${xExpressions.first}, ${yExpressions.first})…';
  }
}
