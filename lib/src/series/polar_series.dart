part of 'plot_series.dart';

/// A polar curve drawn as a closed loop through the origin.
///
/// Provide either [rExpression] (an expression in `theta` that
/// returns the radius at each angle) or [points] (a list of
/// pre-computed `(theta, r)` pairs in world units). The
/// renderer walks `theta` from [thetaMin] to [thetaMax]
/// (expressions, default `0..2π`).
///
/// Three construction styles:
/// - **Single curve** — `PolarSeries(rExpression: '1 + cos(theta)', ...)`.
/// - **Family form** — `PolarSeries.family(rExpressions: [...], ...)`. The
///   host pre-expands list expressions like `[1, 2, 3]` into
///   `['1', '2', '3']` before constructing the series; each
///   sub-curve runs the full adaptive sampler.
/// - **Points form** — `PolarSeries.points(points: [...], ...)`. A
///   list of pre-computed `(theta, r)` pairs in world units. The
///   `thetaMin` / `thetaMax` range does not apply.

final class PolarSeries extends PlotSeries {
  /// One or more pre-expanded radius expressions. Null when the
  /// series was constructed via [PolarSeries.points].
  final List<String>? rExpressions;

  /// Lower bound for the angle `theta` in radians, as an expression
  /// (default `'0'`). Evaluated with the active parameters at sample time,
  /// like [ParametricSeries.tMin]. A bound that does not evaluate to a finite
  /// number, or `thetaMax <= thetaMin`, leaves the curve empty with a
  /// [PlotFrameFailureCause.rangeDegenerate] diagnostic.
  final String thetaMin;

  /// Upper bound for the angle `theta` in radians, as an expression
  /// (default `'2 * pi'`). See [thetaMin].
  final String thetaMax;

  /// Optional predicate expression evaluated with `theta`. Null for [PolarSeries.points].
  final String? domainPredicate;

  /// Pre-computed `(theta, r)` pairs. Null when the series was
  /// constructed via a curve constructor.
  final List<Point<double>>? points;

  /// Single-curve constructor. Renders [rExpression] over `[thetaMin, thetaMax]`.
  PolarSeries({
    required String rExpression,
    this.thetaMin = '0',
    this.thetaMax = '2 * pi',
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
  }) : rExpressions = [rExpression],
       points = null {
    final lo = double.tryParse(thetaMin.trim());
    final hi = double.tryParse(thetaMax.trim());
    if (lo != null && hi != null && lo >= hi) {
      throw ArgumentError(
        'PolarSeries: thetaMin ($thetaMin) must be less than '
        'thetaMax ($thetaMax).',
      );
    }
  }

  /// Family curve form constructor. Renders [rExpressions] as polar
  /// sub-curves walked over `[thetaMin, thetaMax]`.
  PolarSeries.family({
    required List<String> rExpressions,
    this.thetaMin = '0',
    this.thetaMax = '2 * pi',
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
         rExpressions.isNotEmpty,
         'PolarSeries.family: `rExpressions` must contain at least one entry.',
       ),
       rExpressions = rExpressions,
       points = null {
    if (rExpressions.isEmpty) {
      throw ArgumentError.value(
        rExpressions,
        'rExpressions',
        'must contain at least one entry',
      );
    }
    // Literal bounds are checked now; expressions are checked at sample time.
    final lo = double.tryParse(thetaMin.trim());
    final hi = double.tryParse(thetaMax.trim());
    if (lo != null && hi != null && lo >= hi) {
      throw ArgumentError(
        'PolarSeries: thetaMin ($thetaMin) must be less than '
        'thetaMax ($thetaMax).',
      );
    }
  }

  /// Pre-computed points form. Renders [points] as an open polyline
  /// in `(theta, r) → (x, y)` order (no implicit last→first segment:
  /// repeat the first point at the end to close a ring).
  ///
  /// There is no `domainPredicate` here: a predicate is an expression over the
  /// sweep, and a literal point list has none.
  PolarSeries.points({
    required List<Point<double>> points,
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
         points.isNotEmpty,
         'PolarSeries.points: `points` must contain at least one entry.',
       ),
       rExpressions = null,
       points = points,
       domainPredicate = null,
       thetaMin = '0',
       thetaMax = '2 * pi' {
    if (points.isEmpty) {
      throw ArgumentError.value(
        points,
        'points',
        'must contain at least one entry',
      );
    }
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      requireFinite(point.x, 'points[$i].x');
      requireFinite(point.y, 'points[$i].y');
    }
  }

  /// Returns a copy with the given fields replaced, preserving the
  /// construction form (curve stays curve, points stays points).
  /// Pass `clear<Field>: true` to explicitly clear a nullable field.
  PolarSeries copyWith({
    List<String>? rExpressions,
    String? thetaMin,
    String? thetaMax,
    List<Point<double>>? points,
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
  }) {
    final resolvedLabel = clearLabel ? null : (label ?? this.label);
    final resolvedStyle = clearStyle ? null : (style ?? this.style);
    final resolvedId = clearId ? null : (id ?? super.id);
    if (this.points != null) {
      return PolarSeries.points(
        points: points ?? this.points!,
        id: resolvedId,
        visible: visible ?? super.visible,
        label: resolvedLabel,
        style: resolvedStyle,
        color: color,
        lineWidth: lineWidth,
        dashPattern: dashPattern,
        yAxis: yAxis ?? this.yAxis,
        showInLegend: showInLegend ?? this.showInLegend,
      );
    }
    return PolarSeries.family(
      rExpressions: rExpressions ?? this.rExpressions!,
      thetaMin: thetaMin ?? this.thetaMin,
      thetaMax: thetaMax ?? this.thetaMax,
      domainPredicate: clearDomainPredicate
          ? null
          : (domainPredicate ?? this.domainPredicate),
      id: resolvedId,
      visible: visible ?? super.visible,
      label: resolvedLabel,
      style: resolvedStyle,
      color: color,
      lineWidth: lineWidth,
      dashPattern: dashPattern,
      yAxis: yAxis ?? this.yAxis,
      showInLegend: showInLegend ?? this.showInLegend,
    );
  }

  /// Equatable fields: all configuration that affects rendering or identity.
  @override
  List<Object?> get props => [
    rExpressions,
    thetaMin,
    thetaMax,
    domainPredicate,
    points,
    ...baseProps,
  ];

  /// The first radius expression, if it was made from expressions.
  @override
  String? defaultLabel(int index) => rExpressions?.first;
}
