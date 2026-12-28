import 'expression_parser.dart';

/// Evaluation that holds even when a host's own parser misbehaves.
///
/// [ExpressionParser] asks implementations not to throw. One that does should
/// leave a gap in its curve, not take the frame down.
extension SafeEvaluation on ExpressionParser {
  /// [ExpressionParser.evaluate], with `double.nan` in place of an error.
  double valueAt(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) {
    try {
      return evaluate(expression, x, parameters);
    } catch (_) {
      return double.nan;
    }
  }

  /// [ExpressionParser.evaluateMany]. Falls back to one value at a time when
  /// that fails or answers with the wrong number of values.
  List<double> valuesAt(
    String expression,
    List<double> xs, [
    Map<String, double> parameters = const {},
  ]) {
    try {
      final values = evaluateMany(expression, xs, parameters);
      if (values.length == xs.length) return values;
    } catch (_) {
      // Only the values that fail by themselves are lost.
    }
    return [for (final x in xs) valueAt(expression, x, parameters)];
  }
}
