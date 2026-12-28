import 'package:flutter/foundation.dart';

import 'implicit_resolution.dart';
import 'list_comprehension.dart' as list_comp;

/// What [ExpressionParser.inspect] found out about a formula.
///
/// ```dart
/// final message = switch (parser.inspect('2*x + ')) {
///   InvalidExpression(:final message) => message,
///   _ => null,
/// };
/// ```
sealed class ExpressionCheck {
  const ExpressionCheck();
}

/// The formula can be evaluated.
final class ValidExpression extends ExpressionCheck {
  /// Creates the result for a formula that uses [variables].
  const ValidExpression({required this.normalized, required this.variables});

  /// The formula in one fixed spelling. Two texts that mean the same, such as
  /// `2x` and `2 * x`, share it.
  final String normalized;

  /// Every name that needs a value: `x`, `t` or `theta` for the curve itself,
  /// and the plot parameters.
  final Set<String> variables;
}

/// The formula cannot be evaluated.
final class InvalidExpression extends ExpressionCheck {
  /// Creates the result for a formula with a mistake.
  const InvalidExpression(this.message, {this.offset});

  /// What is wrong, in a sentence that a person who types a formula can use.
  final String message;

  /// Where in the text the mistake is, if that is known.
  final int? offset;

  @override
  String toString() => message;
}

/// Evaluates the formulas of a plot.
///
/// The default is `MathParser`. Extend this class to use another language or
/// engine, and give it to the sampler:
///
/// ```dart
/// class SawParser extends ExpressionParser {
///   @override
///   double evaluate(
///     String expression,
///     double x, [
///     Map<String, double> parameters = const {},
///   ]) => expression == 'saw' ? x - x.floorToDouble() : double.nan;
/// }
///
/// Plot(
///   spec: PlotSpec(series: [FunctionSeries(expression: 'saw')]),
///   sampler: SyncExpressionSampler(parser: SawParser()),
/// );
/// ```
///
/// Everything except [evaluate] has a working default.
abstract class ExpressionParser {
  /// Lets a parser without state be `const`.
  const ExpressionParser();

  /// The value of [expression] where the curve's own variable is [x].
  ///
  /// That variable is `x` in a function, and `t` or `theta` in a parametric or
  /// polar curve, so all three names mean [x] unless [parameters] has a value
  /// for `t` or `theta`. The other names in the formula are looked up in
  /// [parameters].
  ///
  /// Returns `double.nan` when there is no value. It should not throw.
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]);

  /// The values of [expression] at each of [xs], in the same order.
  ///
  /// Override it when an engine can work on many values at once. The result
  /// has to be the same as from [evaluate].
  List<double> evaluateMany(
    String expression,
    List<double> xs, [
    Map<String, double> parameters = const {},
  ]) => [for (final x in xs) evaluate(expression, x, parameters)];

  /// Checks [expression] without evaluating it, for instance while a person
  /// types it. Null when the parser cannot tell.
  ExpressionCheck? inspect(String expression) => null;

  /// Splits an equation or inequality for an `ImplicitSeries` into one formula
  /// and its relation to 0.
  ImplicitResolution resolveImplicit(String expression) =>
      defaultImplicitInference(expression);

  /// False while an engine that works in the background still computes.
  ///
  /// A curve that is sampled in the meantime is not kept.
  bool get isReady => readySignal.value;

  /// Tells the plot when [isReady] changes, so that it samples again.
  ValueListenable<bool> get readySignal => alwaysReady;

  /// A number that changes whenever the same formula could now give other
  /// values, for instance after a function was redefined. Curves sampled
  /// before are then thrown away.
  int get cacheGeneration => 0;

  /// A signal that stays true, for a parser that has nothing to wait for.
  static final ValueListenable<bool> alwaysReady = ValueNotifier<bool>(true);

  /// The most formulas that [expandListComprehension] returns.
  static const int maxListComprehensionElements =
      list_comp.kMaxListComprehensionElements;

  /// Splits [expression] at its only `=`, `<`, `<=`, `>` or `>=`.
  static ImplicitResolution defaultImplicitInference(String expression) =>
      inferImplicitRelation(expression);

  /// Expands `[1, 2, 3]` and `[k*x for k=1..5]` into single formulas, for
  /// `FunctionSeries.family` and the like.
  static List<String> expandListComprehension(String expression) =>
      list_comp.expandListComprehension(expression);
}
