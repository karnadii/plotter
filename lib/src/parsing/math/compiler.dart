import 'dart:math' as math;

import 'functions.dart';
import 'syntax_tree.dart';

/// The place that a variable is read from.
final class MathSlot {
  /// The current value.
  double value = double.nan;
}

/// Computes a formula from the current values of its variables.
typedef CompiledFormula = double Function();

/// Turns [node] into a closure that reads its variables from [slots].
///
/// Slots are added for names that have none yet. The closure never throws: an
/// undefined value is `double.nan`.
CompiledFormula compileFormula(MathNode node, Map<String, MathSlot> slots) =>
    _Compiler(slots).compile(node);

class _Compiler {
  _Compiler(this._slots);

  final Map<String, MathSlot> _slots;

  MathSlot _slot(String name) => _slots.putIfAbsent(name, MathSlot.new);

  CompiledFormula compile(MathNode node) {
    if (node is! NumberNode && _isConstant(node)) {
      final value = _compile(node)();
      return () => value;
    }
    return _compile(node);
  }

  bool _isConstant(MathNode node) =>
      node is! VariableNode && node.children.every(_isConstant);

  CompiledFormula _compile(MathNode node) {
    switch (node) {
      case NumberNode(:final value):
        return () => value;
      case VariableNode(:final name):
        final slot = _slot(name);
        return () => slot.value;
      case NegateNode(:final operand):
        final f = compile(operand);
        return () => -f();
      case BinaryNode():
        return _binary(node);
      case CallNode(:final function, :final arguments):
        return _call(function, arguments);
      case CompareNode(:final operands, :final relations):
        return _comparison(operands, relations);
      case LogicNode(:final left, :final right, :final isAnd):
        final (a, b) = (compile(left), compile(right));
        return isAnd
            ? () => _holds(a()) && _holds(b()) ? 1 : 0
            : () => _holds(a()) || _holds(b()) ? 1 : 0;
      case PiecewiseNode():
        return _piecewise(node);
      case LetNode(:final variable, :final value, :final body):
        final slot = _slot(variable);
        final (v, f) = (compile(value), compile(body));
        return () {
          slot.value = v();
          return f();
        };
      case SlopeNode(:final body, :final variable):
        return _slope(compile(body), _slot(variable));
      case RangeNode():
        return _range(node);
    }
  }

  static bool _holds(double v) => v != 0 && !v.isNaN;

  CompiledFormula _binary(BinaryNode node) {
    final BinaryNode(:operator, :left, :right) = node;
    if (operator == BinaryOperator.power) return _power(left, right);
    // Reading a number or a variable directly saves one call per value.
    if (right is NumberNode) {
      final f = compile(left);
      final c = right.value;
      return switch (operator) {
        BinaryOperator.add => () => f() + c,
        BinaryOperator.subtract => () => f() - c,
        BinaryOperator.multiply => () => f() * c,
        BinaryOperator.divide => () => f() / c,
        _ => () => f() % c,
      };
    }
    if (left is NumberNode) {
      final c = left.value;
      final f = compile(right);
      return switch (operator) {
        BinaryOperator.add => () => c + f(),
        BinaryOperator.subtract => () => c - f(),
        BinaryOperator.multiply => () => c * f(),
        BinaryOperator.divide => () => c / f(),
        _ => () => c % f(),
      };
    }
    final (a, b) = (compile(left), compile(right));
    return switch (operator) {
      BinaryOperator.add => () => a() + b(),
      BinaryOperator.subtract => () => a() - b(),
      BinaryOperator.multiply => () => a() * b(),
      BinaryOperator.divide => () => a() / b(),
      _ => () => a() % b(),
    };
  }

  /// A power. An exponent that is written as a fraction with an odd
  /// denominator, such as `x^(1/3)`, also takes negative bases.
  CompiledFormula _power(MathNode left, MathNode right) {
    if (left is NumberNode && left.symbol == 'e') {
      final exponent = compile(right);
      return () => math.exp(exponent());
    }
    final base = compile(left);
    if (right is NumberNode) {
      final exponent = right.value;
      if (exponent == 2) {
        return () {
          final v = base();
          return v * v;
        };
      }
      return () => math.pow(base(), exponent).toDouble();
    }
    final (fraction, sign) = right is NegateNode
        ? (right.operand, -1.0)
        : (right, 1.0);
    if (fraction is BinaryNode && fraction.operator == BinaryOperator.divide) {
      final n = compile(fraction.left);
      final d = compile(fraction.right);
      return () {
        final v = base();
        final (numerator, denominator) = (sign * n(), d());
        if (v >= 0 || !isOddInteger(denominator)) {
          return math.pow(v, numerator / denominator).toDouble();
        }
        if (numerator % 1 != 0) return double.nan;
        final root = math.pow(-v, numerator / denominator).toDouble();
        return numerator % 2 == 0 ? root : -root;
      };
    }
    final exponent = compile(right);
    return () => math.pow(base(), exponent()).toDouble();
  }

  CompiledFormula _call(MathFunction function, List<MathNode> arguments) {
    final compiled = [for (final a in arguments) compile(a)];
    final evaluate = function.evaluate;
    // The list belongs to this call alone. A nested call of the same function
    // has a list of its own.
    final values = List<double>.filled(compiled.length, 0);
    if (compiled.length == 1) {
      final argument = compiled.single;
      final direct = _direct[function.name];
      if (direct != null) return () => direct(argument());
      return () {
        values[0] = argument();
        return evaluate(values);
      };
    }
    return () {
      for (var i = 0; i < values.length; i++) {
        values[i] = compiled[i]();
      }
      return evaluate(values);
    };
  }

  /// Functions that need no list of arguments.
  static final Map<String, double Function(double v)> _direct = {
    'exp': math.exp,
    'ln': math.log,
    'log': math.log,
    'sqrt': math.sqrt,
    'atan': math.atan,
    'abs': (v) => v.abs(),
  };

  CompiledFormula _comparison(
    List<MathNode> operands,
    List<Relation> relations,
  ) {
    final values = [for (final o in operands) compile(o)];
    return () {
      var left = values.first();
      for (var i = 0; i < relations.length; i++) {
        final right = values[i + 1]();
        if (left.isNaN || right.isNaN) return 0;
        if (!_compare(left, relations[i], right)) return 0;
        left = right;
      }
      return 1;
    };
  }

  static bool _compare(double a, Relation relation, double b) =>
      switch (relation) {
        Relation.less => a < b,
        Relation.lessEqual => a <= b || _isSame(a, b),
        Relation.greater => a > b,
        Relation.greaterEqual => a >= b || _isSame(a, b),
        Relation.equal => _isSame(a, b),
        Relation.notEqual => !_isSame(a, b),
      };

  /// Equal up to the rounding that `0.1 + 0.2` already has.
  static bool _isSame(double a, double b) =>
      a == b ||
      (a - b).abs() <= 1e-12 * math.max(1, math.max(a.abs(), b.abs()));

  CompiledFormula _piecewise(PiecewiseNode node) {
    final conditions = [for (final b in node.branches) compile(b.condition)];
    final values = [for (final b in node.branches) compile(b.value)];
    final otherwise = node.otherwise == null ? null : compile(node.otherwise!);
    return () {
      for (var i = 0; i < conditions.length; i++) {
        if (_holds(conditions[i]())) return values[i]();
      }
      return otherwise == null ? double.nan : otherwise();
    };
  }

  /// Central difference with the step that balances its two errors.
  CompiledFormula _slope(CompiledFormula f, MathSlot slot) => () {
    final at = slot.value;
    final step = 6e-6 * math.max(1, at.abs());
    slot.value = at + step;
    final after = f();
    slot.value = at - step;
    final before = f();
    slot.value = at;
    return (after - before) / (2 * step);
  };

  /// Longest sum or product that is worked out.
  static const int _maxTerms = 10000;

  CompiledFormula _range(RangeNode node) {
    final slot = _slot(node.variable);
    final body = compile(node.body);
    final (from, to) = (compile(node.from), compile(node.to));
    if (node.operation == RangeOperation.integral) {
      return () => _integrate(body, slot, from(), to());
    }
    final isSum = node.operation == RangeOperation.sum;
    return () {
      final (first, last) = (from(), to());
      if (!first.isFinite || !last.isFinite) return double.nan;
      final count = (last - first + 1e-9).floor() + 1;
      if (count > _maxTerms) return double.nan;
      var result = isSum ? 0.0 : 1.0;
      for (var i = 0; i < count; i++) {
        slot.value = first + i;
        final term = body();
        result = isSum ? result + term : result * term;
      }
      return result;
    };
  }

  // Gauss-Legendre with eight points, exact up to the fifteenth power.
  static const List<(double, double)> _gauss = [
    (0.1834346424956498, 0.362683783378362),
    (0.525532409916329, 0.3137066458778873),
    (0.7966664774136267, 0.2223810344533745),
    (0.9602898564975363, 0.1012285362903763),
  ];

  static double _integrate(
    CompiledFormula f,
    MathSlot slot,
    double from,
    double to,
  ) {
    if (from == to) return 0;
    if (!from.isFinite || !to.isFinite) return double.nan;
    final panels = (to - from).abs().clamp(4, 64).ceil();
    final half = (to - from) / panels / 2;
    var total = 0.0;
    for (var i = 0; i < panels; i++) {
      final middle = from + (2 * i + 1) * half;
      for (final (place, weight) in _gauss) {
        slot.value = middle - place * half;
        final before = f();
        slot.value = middle + place * half;
        total += weight * (before + f());
      }
    }
    return total * half;
  }
}
