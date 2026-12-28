import 'dart:typed_data';

import 'compiler.dart';
import 'syntax_tree.dart';

/// A formula that is ready to be evaluated many times.
final class Formula {
  /// Compiles [tree].
  Formula(this.tree) : variables = Set.unmodifiable(freeVariables(tree)) {
    _run = compileFormula(tree, _slots);
    _parameters = [
      for (final name in variables)
        if (!sweepNames.contains(name)) (name, _slots[name]!),
    ];
  }

  /// Names for the variable that a curve runs along: `x` in a function, `t` in
  /// a parametric curve and `theta` in a polar one.
  static const List<String> sweepNames = ['x', 't', 'theta'];

  /// What the formula says.
  final MathNode tree;

  /// Names in the formula that need a value.
  final Set<String> variables;

  final Map<String, MathSlot> _slots = {};
  late final CompiledFormula _run;
  late final List<(String, MathSlot)> _parameters;

  /// The value at [x], with [parameters] for the other names.
  double evaluate(double x, Map<String, double> parameters) {
    if (!_bind(parameters)) return double.nan;
    _sweep.value = x;
    return _run();
  }

  /// The values at each of [xs].
  List<double> evaluateMany(List<double> xs, Map<String, double> parameters) {
    final values = Float64List(xs.length);
    if (!_bind(parameters)) {
      return values..fillRange(0, values.length, double.nan);
    }
    final sweep = _sweep;
    for (var i = 0; i < values.length; i++) {
      sweep.value = xs[i];
      values[i] = _run();
    }
    return values;
  }

  static final MathSlot _unused = MathSlot();
  MathSlot _sweep = _unused;

  /// Puts [parameters] into their places. False when the formula names two
  /// variables that the curve could run along and only one can: `x + t` needs
  /// a value for `t`.
  bool _bind(Map<String, double> parameters) {
    for (final (name, slot) in _parameters) {
      slot.value = parameters[name] ?? double.nan;
    }
    _sweep = _unused;
    for (final name in sweepNames) {
      final slot = _slots[name];
      if (slot == null || !variables.contains(name)) continue;
      final given = name == 'x' ? null : parameters[name];
      if (given != null) {
        slot.value = given;
      } else if (identical(_sweep, _unused)) {
        _sweep = slot;
      } else {
        return false;
      }
    }
    return true;
  }
}
