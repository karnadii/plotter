import 'dart:ui' show Offset;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import '../core/plot_transform.dart';

/// A point in the plane whose coordinates are numbers or expressions.
///
/// Geometry series (segments, lines, circles, polygons, ...) take their
/// positions as [PlotPoint]s so a figure can follow parameters: a segment
/// between two draggable points is
/// `SegmentSeries(start: PlotPoint('a', 'b'), end: PlotPoint('c', 'd'))`, and
/// the sampler re-evaluates it whenever the parameters change. A fixed point is
/// `const PlotPoint.at(1, 2)`.
///
/// Coordinates are expressions in the same language as every other series
/// (`'a + 1'`, `'2*cos(t0)'`, `'pi/2'`), evaluated with the live parameters. A
/// coordinate that is just a number is recognised without parsing. Like the
/// rest of `src/series`, this is a plain value: no callbacks, no widgets.
@immutable
final class PlotPoint extends Equatable {
  /// A point from two coordinate expressions.
  const PlotPoint(String x, String y) : _x = x, _y = y;

  /// A fixed point at ([x], [y]). Const-friendly, so polygons of fixed
  /// vertices can stay `const`.
  const PlotPoint.at(double x, double y) : _x = x, _y = y;

  /// A fixed point at [offset].
  factory PlotPoint.fromOffset(Offset offset) =>
      PlotPoint.at(offset.dx, offset.dy);

  /// The origin, `(0, 0)`.
  static const zero = PlotPoint.at(0, 0);

  // Each coordinate is a `double` (fixed point) or a `String` (expression).
  final Object _x;
  final Object _y;

  /// The x coordinate as an expression string (a fixed value prints as its
  /// shortest exact decimal form).
  String get x => '$_x';

  /// The y coordinate as an expression string.
  String get y => '$_y';

  /// The x value when it is a plain number (a fixed value, or an expression
  /// that parses as one); `null` when it needs evaluating.
  double? get xLiteral => _literal(_x);

  /// The y value when it is a plain number; see [xLiteral].
  double? get yLiteral => _literal(_y);

  /// Both coordinates as an [Offset] when neither needs evaluating.
  Offset? get literalOffset {
    final px = xLiteral;
    final py = yLiteral;
    return px == null || py == null ? null : Offset(px, py);
  }

  /// Where [transform] takes this point. Coordinates that are formulas stay
  /// formulas, so the result still follows the parameters.
  PlotPoint transformedBy(PlotTransform transform) {
    if (literalOffset case final at?) {
      return PlotPoint.fromOffset(transform.apply(at));
    }
    final shift = transform.apply(Offset.zero);
    final dx = transform.apply(const Offset(1, 0)) - shift;
    final dy = transform.apply(const Offset(0, 1)) - shift;
    return PlotPoint(
      weightedSum([(dx.dx, x), (dy.dx, y)], shift.dx),
      weightedSum([(dx.dy, x), (dy.dy, y)], shift.dy),
    );
  }

  /// The formula for the sum of [terms], each with its factor, and [constant]:
  /// a plain number when all of them are.
  @internal
  static String weightedSum(
    List<(double, String)> terms, [
    double constant = 0,
  ]) {
    var sum = constant;
    final formulas = <String>[];
    for (final (factor, term) in terms) {
      if (literalOf(term) case final value?) {
        sum += factor * value;
      } else if (factor != 0) {
        formulas.add(factor == 1 ? '($term)' : '$factor * ($term)');
      }
    }
    if (sum != 0 || formulas.isEmpty) formulas.add('$sum');
    return formulas.join(' + ');
  }

  /// Resolves the point, evaluating non-numeric coordinates with [evaluate].
  /// The result can hold `NaN` or infinities; callers decide what an undefined
  /// point means.
  Offset resolve(double Function(String expression) evaluate) =>
      Offset(_resolve(_x, evaluate), _resolve(_y, evaluate));

  /// The value of [expression] when it is a plain number, else `null`.
  static double? literalOf(String expression) =>
      double.tryParse(expression.trim());

  /// Resolves a scalar [expression] (a radius, an angle): the number itself
  /// when it is one, otherwise [evaluate]d.
  static double resolveScalar(
    String expression,
    double Function(String expression) evaluate,
  ) => literalOf(expression) ?? evaluate(expression);

  static double? _literal(Object value) =>
      value is double ? value : literalOf(value as String);

  static double _resolve(
    Object value,
    double Function(String expression) evaluate,
  ) => value is double ? value : resolveScalar(value as String, evaluate);

  // A fixed 1.0 and the expression '1' are the same point, so equality compares
  // the number when there is one.
  @override
  List<Object?> get props => [xLiteral ?? _x, yLiteral ?? _y];

  @override
  String toString() => 'PlotPoint($x, $y)';
}
