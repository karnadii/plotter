import 'package:flutter/foundation.dart';

import 'expression_parser.dart';
import 'implicit_resolution.dart';
import 'math/formula.dart';
import 'math/functions.dart';
import 'math/grammar.dart';
import 'math/relation.dart';
import 'math/syntax_tree.dart';

/// The formula language that a plot understands without any setup.
///
/// Formulas read like they are written by hand:
///
/// * `2x`, `(x+1)(x-1)`, `x²`, `√x`, `|x|`, `5!` and `1.5e-3`
/// * `sin(x)`, `sin 2x`, `sin^2(x)` and `sin^-1(x)`
/// * `{x < 0: -x; x}` for cases, and `x^2 {x > 0}` for a part of a curve
/// * `0 < x <= 2`, `x > 0 and x < 5`: 1 where it holds and 0 elsewhere
/// * `deriv(f, x)`, `integral(f, t, 0, x)`, `sum(f, k, 1, 10)` and
///   `product(f, k, 1, 5)`
///
/// `doc/formulas.md` lists every function. `log(x)` is the natural logarithm,
/// `log10(x)` and `log(base, x)` are the others.
///
/// A name that is none of them is a parameter, and its value comes from
/// [PlotParameters]. [defineFunction] adds functions of your own:
///
/// ```dart
/// final parser = MathParser()..defineFunction('f', body: 'a*x^2 + 1');
/// ```
class MathParser extends ExpressionParser {
  /// Creates a parser that keeps up to [maxCachedExpressions] formulas ready.
  ///
  /// Raise it for a plot that switches between more formulas than that in
  /// every frame.
  MathParser({int maxCachedExpressions = 200})
    : _capacity = maxCachedExpressions {
    if (maxCachedExpressions <= 0) {
      throw ArgumentError.value(
        maxCachedExpressions,
        'maxCachedExpressions',
        'must be positive',
      );
    }
  }

  /// Longest formula that is read, so that a pasted file cannot stall the app.
  static const int maxExpressionLength = 65536;

  /// Names of the built-in functions, for a completion list.
  static List<String> get functionNames => [
    ...{for (final f in mathFunctions.values) f.name},
    'deriv',
    'integral',
    'sum',
    'product',
    'if',
  ]..sort();

  final int _capacity;
  final Map<String, FormulaDefinition> _functions = {};
  int _generation = 0;

  /// Formulas by their text, the most recently used last. A text that is no
  /// formula is kept too, so that it is read only once.
  final Map<String, _Entry> _entries = {};

  /// How many formulas were read, for tests of the cache.
  @visibleForTesting
  int parseCount = 0;

  @override
  int get cacheGeneration => _generation;

  /// Adds the function [name], or replaces the one that has this name.
  ///
  /// [body] is a formula of [parameters]. It can use other functions of yours
  /// and any plot parameter.
  void defineFunction(
    String name, {
    required String body,
    List<String> parameters = const ['x'],
  }) {
    final identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
    if (!identifier.hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'must be a simple name');
    }
    if (parameters.isEmpty || !parameters.every(identifier.hasMatch)) {
      throw ArgumentError.value(
        parameters,
        'parameters',
        'must be simple names',
      );
    }
    _functions[name] = (body: body, parameters: List.unmodifiable(parameters));
    _reset();
  }

  /// Removes every function that [defineFunction] added.
  void clearFunctions() {
    if (_functions.isEmpty) return;
    _functions.clear();
    _reset();
  }

  void _reset() {
    _entries.clear();
    _generation++;
  }

  _Entry _read(String expression) {
    final known = _entries.remove(expression);
    if (known != null) return _entries[expression] = known;
    if (_entries.length >= _capacity) _entries.remove(_entries.keys.first);
    parseCount++;
    _Entry entry;
    try {
      if (expression.length > maxExpressionLength) {
        throw const FormatException(
          'The formula is longer than $maxExpressionLength characters',
        );
      }
      entry = _Entry(Formula(parseFormula(expression, functions: _functions)));
    } on FormatException catch (e) {
      entry = _Entry.failed(InvalidExpression(e.message, offset: e.offset));
    }
    return _entries[expression] = entry;
  }

  /// The formula in [expression], or null when it has a mistake.
  Formula? _formula(String expression) {
    return _read(expression).formula;
  }

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) => _formula(expression)?.evaluate(x, parameters) ?? double.nan;

  @override
  List<double> evaluateMany(
    String expression,
    List<double> xs, [
    Map<String, double> parameters = const {},
  ]) =>
      _formula(expression)?.evaluateMany(xs, parameters) ??
      List.filled(xs.length, double.nan);

  @override
  ExpressionCheck inspect(String expression) => _read(expression).check;

  @override
  ImplicitResolution resolveImplicit(String expression) =>
      splitRelation(expression);
}

/// A formula, or why there is none.
class _Entry {
  _Entry(Formula this.formula)
    : check = ValidExpression(
        normalized: plainText(formula.tree),
        variables: formula.variables,
      );

  _Entry.failed(this.check) : formula = null;

  final Formula? formula;
  final ExpressionCheck check;
}
