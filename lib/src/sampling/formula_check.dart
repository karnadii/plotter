import '../frame/plot_frame.dart';
import '../parsing/expression_parser.dart';
import '../parsing/implicit_resolution.dart';
import '../parsing/math/formula.dart';
import '../series/plot_point.dart';
import '../series/plot_series.dart';

/// The diagnostic for the first formula of [series] that [parser] rejects, or
/// that uses a name without a value in [parameters]. Null when all of them can
/// be drawn, or when the parser cannot tell.
PlotFrameDiagnostic? formulaDiagnostic(
  PlotSeries series,
  ExpressionParser parser,
  Map<String, double> parameters,
) {
  if (series case ImplicitSeries(:final expression?)) {
    if (isUndrawable(parser.resolveImplicit(expression))) {
      return _mistakeIn(
        expression,
        'only "=", "<", ">", "<=", ">=" and chains such as 1 < x < 2 '
        'have a line to draw',
      );
    }
  }
  for (final formula in _formulasOf(series, parser)) {
    if (PlotPoint.literalOf(formula) != null) continue;
    final mistake = switch (parser.inspect(formula)) {
      InvalidExpression(:final message) => message,
      ValidExpression(:final variables) => _missingValue(
        variables,
        parameters,
        hasY: _coversThePlane(series),
      ),
      null => null,
    };
    if (mistake != null) return _mistakeIn(formula, mistake);
  }
  return null;
}

PlotFrameDiagnostic _mistakeIn(String formula, String mistake) {
  final text = formula.length <= 80 ? formula : '${formula.substring(0, 80)}…';
  return PlotFrameDiagnostic(
    cause: PlotFrameFailureCause.expressionInvalid,
    message: 'Cannot plot "$text": $mistake',
  );
}

/// Whether [relation] compares two sides in a way that no line shows, such as
/// `x != 0`. A comparison in braces or parentheses is part of a formula.
bool isUndrawable(ImplicitResolution relation) {
  if (relation.operatorExplicit) return false;
  var depth = 0;
  for (final char in relation.rewrittenExpression.split('')) {
    switch (char) {
      case '(' || '{' || '[':
        depth++;
      case ')' || '}' || ']':
        depth--;
      case '<' || '>' || '=' || '≤' || '≥' || '≠' when depth == 0:
        return true;
    }
  }
  return false;
}

/// Says which of [variables] has no value, if one has none.
///
/// `x`, `t` and `theta` all name the variable that a curve runs along, so two
/// of them only work together when one is a parameter.
String? _missingValue(
  Set<String> variables,
  Map<String, double> parameters, {
  required bool hasY,
}) {
  String? sweep;
  for (final name in variables) {
    if (Formula.sweepNames.contains(name)) {
      if (name != 'x' && parameters.containsKey(name)) continue;
      if (sweep != null) {
        return '"$sweep" and "$name" both stand for the variable of the curve';
      }
      sweep = name;
    } else if (!parameters.containsKey(name) && !(hasY && name == 'y')) {
      return '"$name" has no value';
    }
  }
  return null;
}

/// Whether the formulas of [series] have a value for each x and y.
bool _coversThePlane(PlotSeries series) => switch (series) {
  ImplicitSeries() ||
  HeatmapSeries() ||
  ContourSeries() ||
  SlopeFieldSeries() ||
  VectorFieldSeries() => true,
  _ => false,
};

/// Whether a formula of [series] mentions one of [parameters].
bool usesAnyParameter(PlotSeries series, Set<String> parameters) =>
    _formulasOf(series, null).any(
      (formula) => _name
          .allMatches(formula)
          .any((match) => parameters.contains(match[0])),
    );

final RegExp _name = RegExp('[A-Za-z_][A-Za-z_0-9]*');

Iterable<String> _formulasOf(
  PlotSeries series,
  ExpressionParser? parser,
) => switch (series) {
  FunctionSeries s => [...s.expressions, ?s.xMin, ?s.xMax, ?s.domainPredicate],
  ParametricSeries s => [
    ...s.xExpressions,
    ...s.yExpressions,
    s.tMin,
    s.tMax,
    ?s.domainPredicate,
  ],
  PolarSeries s => [
    ...?s.rExpressions,
    s.thetaMin,
    s.thetaMax,
    ?s.domainPredicate,
  ],
  ImplicitSeries s => [
    if (s.expression case final relation?)
      parser?.resolveImplicit(relation).rewrittenExpression ?? relation,
    ?s.lhsExpression,
    ?s.rhsExpression,
  ],
  RegionBetweenSeries s => [
    s.upperExpression,
    s.lowerExpression,
    ?s.xMin,
    ?s.xMax,
    ?s.domainPredicate,
  ],
  HeatmapSeries(:final expression) ||
  ContourSeries(:final expression) ||
  SlopeFieldSeries(:final expression) => [expression],
  VectorFieldSeries s => [s.dxExpression, s.dyExpression],
  ComplexPointSeries s => [...s.realExpressions, ...s.imaginaryExpressions],
  PointSeries s => [..._point(s.position), ?s.domainPredicate],
  TextSeries s => [..._point(s.position), ?s.domainPredicate],
  DataSeries s => [?s.domainPredicate],
  TableSeries s => [for (final column in s.columns) ?column.expression],
  NumberLineSeries s => [?s.min, ?s.max, s.yLevel],
  ImageSeries s => _point(s.center),
  SegmentSeries s => [..._point(s.start), ..._point(s.end)],
  LineSeries s => [..._point(s.point1), ..._point(s.point2)],
  RaySeries s => [..._point(s.origin), ..._point(s.through)],
  CircleSeries s => [..._point(s.center), s.radius],
  EllipseSeries s => [..._point(s.center), s.radiusX, s.radiusY, s.rotation],
  RectangleSeries s => [..._point(s.center), s.width, s.height, s.rotation],
  ConicSeries s => [s.a, s.b, s.c, s.d, s.e, s.f],
  ArcSeries s => [..._point(s.center), s.radius, s.startAngle, s.endAngle],
  AngleSeries s => [
    ..._point(s.point1),
    ..._point(s.vertex),
    ..._point(s.point2),
    s.radius,
  ],
  PolygonSeries s => s.vertices.expand(_point),
  BezierSeries s => s.points.expand(_point),
  VectorSeries s => s.vectors.expand((v) => [..._point(v.origin), v.dx, v.dy]),
  _ => const [],
};

/// The coordinates of [point] that are formulas and not plain numbers.
Iterable<String> _point(PlotPoint? point) => [
  if (point != null && point.xLiteral == null) point.x,
  if (point != null && point.yLiteral == null) point.y,
];
