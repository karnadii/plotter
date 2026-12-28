import 'functions.dart';
import 'syntax_tree.dart';

const NumberNode _zero = NumberNode(0);
const NumberNode _one = NumberNode(1);

bool _isNumber(MathNode node, double value) =>
    node is NumberNode && node.value == value;

MathNode _add(MathNode a, MathNode b) {
  if (_isNumber(a, 0)) return b;
  if (_isNumber(b, 0)) return a;
  return BinaryNode(BinaryOperator.add, a, b);
}

MathNode _subtract(MathNode a, MathNode b) {
  if (_isNumber(b, 0)) return a;
  if (_isNumber(a, 0)) return NegateNode(b);
  return BinaryNode(BinaryOperator.subtract, a, b);
}

MathNode _multiply(MathNode a, MathNode b) {
  if (_isNumber(a, 0) || _isNumber(b, 0)) return _zero;
  if (_isNumber(a, 1)) return b;
  if (_isNumber(b, 1)) return a;
  return BinaryNode(BinaryOperator.multiply, a, b);
}

MathNode _divide(MathNode a, MathNode b) =>
    _isNumber(a, 0) ? _zero : BinaryNode(BinaryOperator.divide, a, b);

MathNode _power(MathNode a, MathNode b) =>
    _isNumber(b, 1) ? a : BinaryNode(BinaryOperator.power, a, b);

/// The formulas in [MathFunction.derivative], read once.
final Map<String, MathNode> _templates = {};

/// The derivative of [node] by [variable].
///
/// It is exact wherever every part of [node] has a known derivative, and
/// measured between two close points otherwise. [unique] names a variable that
/// no other part of the formula uses, and [read] parses a formula.
MathNode derivativeOf(
  MathNode node,
  String variable, {
  required String Function(String name) unique,
  required MathNode Function(String formula) read,
}) => _Derivative(variable, unique, read).of(node) ?? SlopeNode(node, variable);

class _Derivative {
  _Derivative(this._variable, this._unique, this._read);

  final String _variable;
  final String Function(String name) _unique;
  final MathNode Function(String formula) _read;

  bool _dependsOn(MathNode node) => switch (node) {
    VariableNode(:final name) => name == _variable,
    _ => node.children.any(_dependsOn),
  };

  /// Null when a part has no known derivative.
  MathNode? of(MathNode node) {
    if (!_dependsOn(node)) return _zero;
    switch (node) {
      case NumberNode():
        return _zero;
      case VariableNode():
        return _one;
      case NegateNode(:final operand):
        final d = of(operand);
        return d == null ? null : NegateNode(d);
      case BinaryNode():
        return _binary(node);
      case CallNode(:final function, :final arguments):
        return _call(function, arguments);
      case PiecewiseNode(:final branches, :final otherwise):
        final values = [for (final b in branches) of(b.value)];
        if (values.contains(null)) return null;
        final last = otherwise == null ? null : of(otherwise);
        if (otherwise != null && last == null) return null;
        return PiecewiseNode([
          for (final (i, b) in branches.indexed)
            (condition: b.condition, value: values[i]!),
        ], last);
      case LetNode(variable: final name, :final value, :final body):
        final outer = of(value);
        final direct = of(body);
        final through = _Derivative(name, _unique, _read).of(body);
        if (outer == null || direct == null || through == null) return null;
        return LetNode(name, value, _add(direct, _multiply(through, outer)));
      case RangeNode(
        :final operation,
        :final body,
        variable: final name,
        :final from,
        :final to,
      ):
        return _range(operation, body, name, from, to);
      case SlopeNode() || CompareNode() || LogicNode():
        return null;
    }
  }

  MathNode? _binary(BinaryNode node) {
    final BinaryNode(:operator, :left, :right) = node;
    if (operator == BinaryOperator.power && !_dependsOn(right)) {
      final d = of(left);
      if (d == null) return null;
      final less = _oneLess(right);
      return _multiply(_multiply(right, _power(left, less)), d);
    }
    final dl = of(left);
    final dr = of(right);
    if (dl == null || dr == null) return null;
    switch (operator) {
      case BinaryOperator.add:
        return _add(dl, dr);
      case BinaryOperator.subtract:
        return _subtract(dl, dr);
      case BinaryOperator.multiply:
        return _add(_multiply(dl, right), _multiply(left, dr));
      case BinaryOperator.divide:
        return _subtract(
          _divide(dl, right),
          _divide(_multiply(left, dr), _power(right, const NumberNode(2))),
        );
      case BinaryOperator.modulo:
        return _dependsOn(right) ? null : dl;
      case BinaryOperator.power:
        final growth = left is NumberNode && left.symbol == 'e'
            ? dr
            : _add(
                _multiply(dr, call('ln', [left])),
                _divide(_multiply(right, dl), left),
              );
        return _multiply(node, growth);
    }
  }

  /// [exponent] minus one. A fraction stays one, as `x^(1/3)` also has a value
  /// left of zero while `x^0.333` has none.
  MathNode _oneLess(MathNode exponent) => switch (exponent) {
    NumberNode(:final value) => NumberNode(value - 1),
    BinaryNode(operator: BinaryOperator.divide, :final left, :final right) =>
      BinaryNode(BinaryOperator.divide, _oneLessBy(left, right), right),
    _ => _subtract(exponent, _one),
  };

  MathNode _oneLessBy(MathNode a, MathNode b) =>
      a is NumberNode && b is NumberNode
      ? NumberNode(a.value - b.value)
      : _subtract(a, b);

  MathNode? _call(MathFunction function, List<MathNode> arguments) {
    if (function.name == 'log' && arguments.length == 2) {
      return of(
        _divide(call('ln', [arguments[1]]), call('ln', [arguments[0]])),
      );
    }
    final template = function.derivative;
    if (template == null || arguments.length != 1) return null;
    final inner = of(arguments.single);
    if (inner == null) return null;
    final name = _unique('u');
    final outer = _renamed(_templates[template] ??= _read(template), 'u', name);
    return _multiply(LetNode(name, arguments.single, outer), inner);
  }

  MathNode? _range(
    RangeOperation operation,
    MathNode body,
    String name,
    MathNode from,
    MathNode to,
  ) {
    if (operation == RangeOperation.product) return null;
    final inside = of(body);
    if (inside == null) return null;
    final total = _dependsOn(body)
        ? RangeNode(operation, inside, name, from, to)
        : _zero;
    if (operation == RangeOperation.sum) {
      return _dependsOn(from) || _dependsOn(to) ? null : total;
    }
    final df = of(from);
    final dt = of(to);
    if (df == null || dt == null) return null;
    // The area grows by the value at a bound that moves.
    MathNode edge(MathNode bound, MathNode speed) =>
        _multiply(LetNode(name, bound, body), speed);
    return _add(total, _subtract(edge(to, dt), edge(from, df)));
  }
}

MathNode _renamed(MathNode node, String from, String to) {
  MathNode visit(MathNode node) => switch (node) {
    VariableNode(:final name) => name == from ? VariableNode(to) : node,
    NegateNode(:final operand) => NegateNode(visit(operand)),
    BinaryNode(:final operator, :final left, :final right) => BinaryNode(
      operator,
      visit(left),
      visit(right),
    ),
    CallNode(:final function, :final arguments) => CallNode(function, [
      for (final a in arguments) visit(a),
    ]),
    _ => node,
  };
  return visit(node);
}
