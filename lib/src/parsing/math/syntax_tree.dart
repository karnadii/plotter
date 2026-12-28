import 'functions.dart';

/// A parsed formula.
sealed class MathNode {
  const MathNode();

  /// The parts this node is made of.
  Iterable<MathNode> get children => const [];

  /// The formula in one fixed spelling: `2x²` and `2 * x ^ 2` read the same.
  @override
  String toString();
}

/// A number, or a constant such as `pi` with its [symbol].
final class NumberNode extends MathNode {
  /// Creates a node for [value].
  const NumberNode(this.value, {this.symbol});

  /// The value.
  final double value;

  /// Name of the constant, if it is one.
  final String? symbol;

  @override
  String toString() {
    final symbol = this.symbol;
    if (symbol != null) return symbol;
    final text = value == value.roundToDouble() && value.abs() < 1e15
        ? value.toStringAsFixed(0)
        : '$value';
    return value < 0 ? '($text)' : text;
  }
}

/// A name whose value is given while the formula is evaluated.
final class VariableNode extends MathNode {
  /// Creates a reference to [name].
  const VariableNode(this.name);

  /// The name.
  final String name;

  @override
  String toString() => plainName(name);
}

/// `-operand`.
final class NegateNode extends MathNode {
  /// Creates the negative of [operand].
  const NegateNode(this.operand);

  /// What is negated.
  final MathNode operand;

  @override
  Iterable<MathNode> get children => [operand];

  @override
  String toString() => '(-$operand)';
}

/// Operators between two numbers.
enum BinaryOperator {
  /// `a + b`.
  add('+'),

  /// `a - b`.
  subtract('-'),

  /// `a * b`.
  multiply('*'),

  /// `a / b`.
  divide('/'),

  /// `a % b`, never negative for a positive `b`.
  modulo('%'),

  /// `a ^ b`.
  power('^');

  const BinaryOperator(this.symbol);

  /// How the operator is written.
  final String symbol;
}

/// `left operator right`.
final class BinaryNode extends MathNode {
  /// Creates an operation on [left] and [right].
  const BinaryNode(this.operator, this.left, this.right);

  /// What is done with the two sides.
  final BinaryOperator operator;

  /// The first operand.
  final MathNode left;

  /// The second operand.
  final MathNode right;

  @override
  Iterable<MathNode> get children => [left, right];

  @override
  String toString() => '($left ${operator.symbol} $right)';
}

/// Relations between two numbers.
enum Relation {
  /// `a < b`.
  less('<'),

  /// `a <= b`.
  lessEqual('<='),

  /// `a > b`.
  greater('>'),

  /// `a >= b`.
  greaterEqual('>='),

  /// `a == b`.
  equal('=='),

  /// `a != b`.
  notEqual('!=');

  const Relation(this.symbol);

  /// How the relation is written.
  final String symbol;
}

/// A chain such as `0 < x <= 2`: 1 where all of it holds and 0 elsewhere.
final class CompareNode extends MathNode {
  /// Compares each of [operands] with the next one.
  const CompareNode(this.operands, this.relations);

  /// The compared values, one more than there are [relations].
  final List<MathNode> operands;

  /// The relations between them.
  final List<Relation> relations;

  @override
  Iterable<MathNode> get children => operands;

  @override
  String toString() {
    final out = StringBuffer('(${operands.first}');
    for (final (i, relation) in relations.indexed) {
      out.write(' ${relation.symbol} ${operands[i + 1]}');
    }
    return '$out)';
  }
}

/// `a and b`, or `a or b`. Every number except 0 counts as true.
final class LogicNode extends MathNode {
  /// Combines [left] and [right].
  const LogicNode(this.left, this.right, {required this.isAnd});

  /// The first condition.
  final MathNode left;

  /// The second condition.
  final MathNode right;

  /// Whether both have to hold, and not just one.
  final bool isAnd;

  @override
  Iterable<MathNode> get children => [left, right];

  @override
  String toString() => '($left ${isAnd ? 'and' : 'or'} $right)';
}

/// A call of a built-in function.
final class CallNode extends MathNode {
  /// Calls [function] with [arguments].
  const CallNode(this.function, this.arguments);

  /// The function.
  final MathFunction function;

  /// Its arguments.
  final List<MathNode> arguments;

  @override
  Iterable<MathNode> get children => arguments;

  @override
  String toString() =>
      '${function.name}(${arguments.map(plainText).join(', ')})';
}

/// A call of the built-in function [name].
CallNode call(String name, List<MathNode> arguments) =>
    CallNode(mathFunctions[name]!, arguments);

/// `{condition: value; condition: value; otherwise}`.
final class PiecewiseNode extends MathNode {
  /// Takes the value of the first of [branches] whose condition holds.
  const PiecewiseNode(this.branches, this.otherwise);

  /// The conditions with their values.
  final List<({MathNode condition, MathNode value})> branches;

  /// The value where no condition holds. The formula is undefined there when
  /// this is null.
  final MathNode? otherwise;

  @override
  Iterable<MathNode> get children => [
    for (final branch in branches) ...[branch.condition, branch.value],
    ?otherwise,
  ];

  @override
  String toString() {
    final parts = [
      for (final (:condition, :value) in branches)
        '${plainText(condition)}: ${plainText(value)}',
      if (otherwise case final value?) plainText(value),
    ];
    return '{${parts.join('; ')}}';
  }
}

/// What a [RangeNode] does with its body.
enum RangeOperation {
  /// The area under the body.
  integral,

  /// The sum of the body over whole numbers.
  sum,

  /// The product of the body over whole numbers.
  product,
}

/// `integral(body, variable, from, to)`, and `sum` and `product` like it.
final class RangeNode extends MathNode {
  /// Runs [variable] from [from] to [to].
  const RangeNode(this.operation, this.body, this.variable, this.from, this.to);

  /// What is done with the values of [body].
  final RangeOperation operation;

  /// The formula that is evaluated for each value of [variable].
  final MathNode body;

  /// Name of the variable, unique within the whole formula.
  final String variable;

  /// Where the variable starts.
  final MathNode from;

  /// Where it ends.
  final MathNode to;

  @override
  Iterable<MathNode> get children => [body, from, to];

  @override
  String toString() =>
      '${operation.name}(${plainText(body)}, ${plainName(variable)}, '
      '${plainText(from)}, ${plainText(to)})';
}

/// The slope of [body], measured between two close points.
///
/// Only for what has no exact derivative.
final class SlopeNode extends MathNode {
  /// Measures how [body] changes with [variable].
  const SlopeNode(this.body, this.variable);

  /// The formula.
  final MathNode body;

  /// The variable that moves.
  final String variable;

  @override
  Iterable<MathNode> get children => [body];

  @override
  String toString() => 'deriv(${plainText(body)}, ${plainName(variable)})';
}

/// [body] with [variable] standing for [value].
final class LetNode extends MathNode {
  /// Binds [variable] to [value] inside [body].
  const LetNode(this.variable, this.value, this.body);

  /// Name of the variable, unique within the whole formula.
  final String variable;

  /// What the variable stands for.
  final MathNode value;

  /// The formula that uses it.
  final MathNode body;

  @override
  Iterable<MathNode> get children => [value, body];

  @override
  String toString() => '($body where ${plainName(variable)} = $value)';
}

/// [node] as text, without brackets around the whole of it.
String plainText(MathNode node) {
  final text = '$node';
  return switch (node) {
    BinaryNode() ||
    NegateNode() ||
    CompareNode() ||
    LogicNode() ||
    LetNode() => text.substring(1, text.length - 1),
    _ => text,
  };
}

/// [name] as the formula spells it, without the mark that makes a bound
/// variable unique.
String plainName(String name) => name.split('#').first;

/// Names in [node] that need a value from outside.
Set<String> freeVariables(MathNode node) {
  final names = <String>{};
  void visit(MathNode node) {
    if (node is VariableNode && !node.name.contains('#')) names.add(node.name);
    node.children.forEach(visit);
  }

  visit(node);
  return names;
}
