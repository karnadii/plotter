import '../series/plot_parameters.dart';

/// Rewrites the [variable] of a curve to `x`, which every
/// parser reads as the variable that the curve runs along.
///
/// Only whole names are replaced. `t` and `theta` are understood as they are.
String rewriteSweepVariable(String expression, String variable) {
  if (const {'t', 'theta', 'x'}.contains(variable)) return expression;
  final name = RegExp(
    '(?<![A-Za-z0-9_])${RegExp.escape(variable)}(?![A-Za-z0-9_])',
  );
  return expression.replaceAll(name, 'x');
}

/// [rewriteSweepVariable] for an optional formula.
String? rewriteNullableSweepVariable(String? expression, String variable) =>
    expression == null ? null : rewriteSweepVariable(expression, variable);

/// [parameters] without the one that has the name of the curve's own variable:
/// in `cos(t)` of a parametric curve, `t` runs along the curve even when the
/// plot also has a parameter `t`.
PlotParameters withoutSweep(PlotParameters parameters, String name) =>
    parameters.values.containsKey(name)
    ? PlotParameters({...parameters.values}..remove(name))
    : parameters;
