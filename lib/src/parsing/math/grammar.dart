import 'dart:math' as math;

import 'derivative.dart';
import 'functions.dart';
import 'lexer.dart';
import 'syntax_tree.dart';

/// A function that the host defined, as text.
typedef FormulaDefinition = ({String body, List<String> parameters});

/// Names that always stand for the same number.
const Map<String, double> mathConstants = {
  'pi': math.pi,
  'e': math.e,
  'infinity': double.infinity,
};

/// Reads [source] as a formula.
///
/// Calls of [functions] are replaced by their bodies. Throws a
/// [FormatException] that says what is wrong and where.
MathNode parseFormula(
  String source, {
  Map<String, FormulaDefinition> functions = const {},
}) => _Grammar(source, functions, _Names(), const {}, const {}).parse();

/// Numbers the variables that belong to one part of the formula, so that the
/// `k` of a sum and a `k` outside of it stay apart.
class _Names {
  int _next = 0;

  String unique(String name) => '${plainName(name)}#${_next++}';
}

/// How tightly an operator holds its operands.
abstract final class _Binding {
  static const int or = 1;
  static const int and = 2;
  static const int not = 3;
  static const int compare = 4;
  static const int sum = 5;
  static const int product = 6;
  static const int sign = 7;
  static const int power = 8;
}

class _Grammar {
  _Grammar(
    this._source,
    this._functions,
    this._names,
    this._scope,
    this._callers,
  ) : _tokens = tokenize(_source);

  /// Deeper formulas are refused before they exhaust the stack.
  static const int _maxDepth = 200;

  /// Every operator can make the tree one level deeper, also without nesting:
  /// `a + b + c` is `(a + b) + c`. A formula with more is refused for the same
  /// reason.
  static const int _maxOperators = 2000;

  static const Map<String, Relation> _relations = {
    '<': Relation.less,
    '<=': Relation.lessEqual,
    '>': Relation.greater,
    '>=': Relation.greaterEqual,
    '==': Relation.equal,
    '!=': Relation.notEqual,
  };

  static const Map<String, (BinaryOperator, int)> _binaryOperators = {
    '+': (BinaryOperator.add, _Binding.sum),
    '-': (BinaryOperator.subtract, _Binding.sum),
    '*': (BinaryOperator.multiply, _Binding.product),
    '/': (BinaryOperator.divide, _Binding.product),
    '%': (BinaryOperator.modulo, _Binding.product),
  };

  static const Set<String> _words = {'and', 'or', 'not'};

  final String _source;
  final Map<String, FormulaDefinition> _functions;
  final _Names _names;

  /// Unique names of the variables that are bound here.
  Map<String, String> _scope;

  /// Host functions whose bodies this formula is part of.
  final Set<String> _callers;

  int _depth = 0;
  int _operators = 0;
  final List<MathToken> _tokens;
  int _index = 0;

  /// How many absolute value bars are open.
  int _bars = 0;

  MathToken get _token => _tokens[_index];

  MathNode parse() {
    if (_token.kind == MathTokenKind.end) _fail('The formula is empty');
    final node = _expression(0);
    if (_token.isSymbol('=')) {
      _fail('An equation has no value. Write "==" to compare');
    }
    if (_token.kind != MathTokenKind.end) {
      _fail('"${_token.text}" does not belong here');
    }
    return node;
  }

  Never _fail(String message, [MathToken? at]) =>
      throw FormatException(message, _source, (at ?? _token).offset);

  bool _accept(String symbol) {
    if (!_token.isSymbol(symbol)) return false;
    _index++;
    return true;
  }

  void _expect(String symbol, String after) {
    if (!_accept(symbol)) _fail('"$symbol" is missing after $after');
  }

  bool _isWord(String word) =>
      _token.kind == MathTokenKind.name && _token.text == word;

  MathNode _expression(int binding) {
    if (++_depth > _maxDepth) _fail('The formula is nested too deeply');
    var left = _operand();
    while (true) {
      final next = _operator(left, binding);
      if (next == null) break;
      _countOperator();
      left = next;
    }
    _depth--;
    return left;
  }

  void _countOperator() {
    if (++_operators > _maxOperators) _fail('The formula is too long');
  }

  /// Extends [left] by the operator that follows, if it binds tighter than
  /// [binding].
  MathNode? _operator(MathNode left, int binding) {
    final token = _token;
    if (token.isSymbol('!')) {
      _index++;
      return call('factorial', [left]);
    }
    if (token.isSymbol('^')) {
      // Powers group from the right: `2^3^2` is `2^9`.
      _index++;
      return BinaryNode(
        BinaryOperator.power,
        left,
        _expression(_Binding.power),
      );
    }
    if (token.kind == MathTokenKind.symbol) {
      if (_binaryOperators[token.text] case (final operator, final strength)) {
        if (strength <= binding) return null;
        _index++;
        return BinaryNode(operator, left, _expression(strength));
      }
      if (_relations.containsKey(token.text)) {
        if (_Binding.compare <= binding) return null;
        return _comparison(left);
      }
    }
    if (_isWord('and') || _isWord('or')) {
      final isAnd = _isWord('and');
      final strength = isAnd ? _Binding.and : _Binding.or;
      if (strength <= binding) return null;
      _index++;
      return LogicNode(left, _expression(strength), isAnd: isAnd);
    }
    if (_startsOperand && _Binding.product > binding) {
      if (token.kind == MathTokenKind.number &&
          _tokens[_index - 1].kind == MathTokenKind.number) {
        _fail('An operator is missing before "${token.text}"');
      }
      // `2x` and `(x+1)(x-1)` multiply.
      return BinaryNode(
        BinaryOperator.multiply,
        left,
        _expression(_Binding.product),
      );
    }
    return null;
  }

  MathNode _comparison(MathNode first) {
    final operands = [first];
    final relations = <Relation>[];
    while (_relations[_token.text] != null &&
        _token.kind == MathTokenKind.symbol) {
      relations.add(_relations[_token.text]!);
      _index++;
      operands.add(_expression(_Binding.compare));
    }
    return CompareNode(operands, relations);
  }

  /// Whether the current token can begin an operand.
  bool get _startsOperand => switch (_token.kind) {
    MathTokenKind.number => true,
    MathTokenKind.name => !_words.contains(_token.text),
    MathTokenKind.symbol =>
      const {'(', '{', '√'}.contains(_token.text) ||
          (_token.text == '|' && _bars == 0),
    MathTokenKind.end => false,
  };

  MathNode _operand() {
    final token = _token;
    _index++;
    switch (token.kind) {
      case MathTokenKind.number:
        return NumberNode(token.value);
      case MathTokenKind.name:
        return _name(token);
      case MathTokenKind.end:
        _index--;
        _fail('The formula ends too early');
      case MathTokenKind.symbol:
        break;
    }
    switch (token.text) {
      case '(':
        final bars = _bars;
        _bars = 0;
        final node = _expression(0);
        _bars = bars;
        _expect(')', 'the formula in parentheses');
        return node;
      case '|':
        _bars++;
        final node = _expression(0);
        _bars--;
        _expect('|', 'the absolute value');
        return call('abs', [node]);
      case '{':
        return _piecewise();
      case '-':
        final node = _expression(_Binding.sign);
        return node is NumberNode && node.symbol == null
            ? NumberNode(-node.value)
            : NegateNode(node);
      case '+':
        return _expression(_Binding.sign);
      case '√':
        return call('sqrt', [_expression(_Binding.power)]);
    }
    _index--;
    _fail('A value is missing before "${token.text}"');
  }

  MathNode _name(MathToken token) {
    final name = token.text;
    if (name == 'not') {
      return CompareNode(
        [_expression(_Binding.not), const NumberNode(0)],
        const [Relation.equal],
      );
    }
    if (_words.contains(name)) {
      _fail('A condition is missing before "$name"', token);
    }
    final isCalled = _token.isSymbol('(');
    final definition = _functions[name];
    if (isCalled && definition != null) return _defined(token, definition);
    final bound = _scope[name];
    if (bound != null) return VariableNode(bound);
    if (isCalled) {
      switch (name) {
        case 'deriv':
          return _derivative(token);
        case 'integral' || 'sum' || 'product':
          return _range(token, RangeOperation.values.byName(name));
        case 'if':
          return _condition(token);
      }
    }
    final function = mathFunction(name);
    if (function != null) {
      if (isCalled) return CallNode(function, _argumentsOf(token, function));
      if (function.isPrefix) {
        if (_token.isSymbol('^')) return _powerOfFunction(token, function);
        if (_startsOperand) return CallNode(function, [_bareArgument()]);
        _fail('"$name" needs an argument', token);
      }
    }
    final constant = mathConstants[name] ?? (name == 'Pi' ? math.pi : null);
    if (constant != null) {
      return NumberNode(constant, symbol: name.toLowerCase());
    }
    if (isCalled && _looksLikeFunction(name)) {
      _fail('There is no function "$name"', token);
    }
    // The angle of a polar curve goes by any capitalization.
    return VariableNode(name.toLowerCase() == 'theta' ? 'theta' : name);
  }

  /// `a(x+1)` and `x_1(x+1)` multiply, but `foo(x)` is more likely a function
  /// that does not exist.
  static bool _looksLikeFunction(String name) =>
      name.length > 1 &&
      name.toLowerCase() != 'theta' &&
      !name.contains(RegExp('[0-9_]'));

  List<MathNode> _parenthesized(MathToken token) {
    _index++;
    final arguments = <MathNode>[];
    final bars = _bars;
    _bars = 0;
    if (!_token.isSymbol(')')) {
      do {
        arguments.add(_expression(0));
      } while (_accept(',') || _accept(';'));
    }
    _bars = bars;
    _expect(')', 'the arguments of "${token.text}"');
    return arguments;
  }

  List<MathNode> _argumentsOf(MathToken token, MathFunction function) {
    final arguments = _parenthesized(token);
    final (least, most) = (function.minArguments, function.maxArguments);
    final count = arguments.length;
    if (count < least || (most != null && count > most)) {
      final wanted = most == least
          ? '$least'
          : most == null
          ? 'at least $least'
          : '$least to $most';
      _fail(
        '"${token.text}" takes $wanted ${wanted == '1' ? 'argument' : 'arguments'}, not $count',
        token,
      );
    }
    return arguments;
  }

  /// The `2x` of `sin 2x`: everything that is multiplied without a sign.
  MathNode _bareArgument() {
    var node = _expression(_Binding.power);
    while (_startsOperand &&
        !(_token.kind == MathTokenKind.name &&
            mathFunction(_token.text) != null)) {
      _countOperator();
      node = BinaryNode(
        BinaryOperator.multiply,
        node,
        _expression(_Binding.power),
      );
    }
    return node;
  }

  /// `sin^2(x)` is the square of `sin(x)`, and `sin^-1(x)` the inverse.
  MathNode _powerOfFunction(MathToken token, MathFunction function) {
    _index++;
    final exponent = _token.isSymbol('(')
        ? _parenthesized(token).single
        : _signedNumber();
    final inverse = function.inverse;
    if (exponent is NumberNode && exponent.value == -1 && inverse != null) {
      final inverted = mathFunction(inverse)!;
      return CallNode(
        inverted,
        _token.isSymbol('(')
            ? _argumentsOf(token, inverted)
            : [_bareArgument()],
      );
    }
    if (!_startsOperand) _fail('"${token.text}" needs an argument');
    final value = CallNode(
      function,
      _token.isSymbol('(') ? _argumentsOf(token, function) : [_bareArgument()],
    );
    return BinaryNode(BinaryOperator.power, value, exponent);
  }

  MathNode _signedNumber() {
    final sign = _accept('-') ? -1 : 1;
    final token = _token;
    if (token.kind == MathTokenKind.number) {
      _index++;
      return NumberNode(sign * token.value);
    }
    if (token.kind != MathTokenKind.name) _fail('An exponent is missing');
    _index++;
    final node = VariableNode(_scope[token.text] ?? token.text);
    return sign < 0 ? NegateNode(node) : node;
  }

  /// Puts the arguments of a host function into its body.
  MathNode _defined(MathToken token, FormulaDefinition definition) {
    final arguments = _parenthesized(token);
    final parameters = definition.parameters;
    if (arguments.length != parameters.length) {
      _fail(
        '"${token.text}" takes ${parameters.length} arguments, '
        'not ${arguments.length}',
        token,
      );
    }
    if (_callers.contains(token.text)) {
      _fail('"${token.text}" is defined by itself', token);
    }
    final unique = [for (final name in parameters) _names.unique(name)];
    final MathNode body;
    try {
      body = _Grammar(
        definition.body,
        _functions,
        _names,
        {for (final (i, name) in parameters.indexed) name: unique[i]},
        {..._callers, token.text},
      ).parse();
    } on FormatException catch (e) {
      _fail('In "${token.text}": ${e.message}', token);
    }
    var node = body;
    for (var i = arguments.length - 1; i >= 0; i--) {
      node = LetNode(unique[i], arguments[i], node);
    }
    return node;
  }

  /// `if(condition, value, otherwise)`.
  MathNode _condition(MathToken token) {
    final arguments = _parenthesized(token);
    if (arguments.length < 2 || arguments.length > 3) {
      _fail('"if" takes a condition, a value and another value', token);
    }
    return PiecewiseNode([
      (condition: arguments[0], value: arguments[1]),
    ], arguments.elementAtOrNull(2));
  }

  static const _otherwise = {'else', 'otherwise', 'default'};

  /// `{x < 0: -x; x}`, also with commas and with `else:` before the last case. `{x > 0}` alone is 1 where the
  /// condition holds and undefined elsewhere, so `x^2 {x > 0}` is half a
  /// parabola.
  MathNode _piecewise() {
    final branches = <({MathNode condition, MathNode value})>[];
    MathNode? otherwise;
    final bars = _bars;
    _bars = 0;
    do {
      if (otherwise != null) {
        _fail('Only the last case can go without a condition');
      }
      final first = _expression(0);
      if (!_accept(':')) {
        otherwise = first;
      } else if (first is VariableNode && _otherwise.contains(first.name)) {
        otherwise = _expression(0);
      } else {
        branches.add((condition: first, value: _expression(0)));
      }
    } while (_accept(';') || _accept(','));
    _bars = bars;
    _expect('}', 'the cases');
    if (branches.isEmpty) {
      final only = otherwise!;
      return only is CompareNode || only is LogicNode
          ? PiecewiseNode([(condition: only, value: const NumberNode(1))], null)
          : only;
    }
    return PiecewiseNode(branches, otherwise);
  }

  /// `deriv(f, x)`: how fast `f` changes with `x`, at the current `x`.
  MathNode _derivative(MathToken token) {
    final arguments = _parenthesized(token);
    final variable = arguments.elementAtOrNull(1);
    if (arguments.length != 2 || variable is! VariableNode) {
      _fail(
        '"deriv" takes a formula and a variable, like deriv(x^2, x)',
        token,
      );
    }
    return derivativeOf(
      arguments[0],
      variable.name,
      unique: _names.unique,
      read: parseFormula,
    );
  }

  /// `integral(f, t, a, b)`, `sum(f, k, 1, n)` and `product(f, k, 1, n)`.
  MathNode _range(MathToken token, RangeOperation operation) {
    Never fail() => _fail(
      '"${token.text}" takes a formula, a variable and two bounds, '
      'like ${token.text}(k^2, k, 0, 4)',
      token,
    );

    // The variable stands after the formula that uses it.
    final variable = _secondArgumentName();
    if (variable == null) fail();
    final unique = _names.unique(variable);
    final outer = _scope;
    _index++;
    _scope = {...outer, variable: unique};
    final body = _expression(0);
    _scope = outer;
    if (!_accept(',')) fail();
    _index++;
    if (!_accept(',')) fail();
    final from = _expression(0);
    if (!_accept(',')) fail();
    final to = _expression(0);
    _expect(')', 'the arguments of "${token.text}"');
    return RangeNode(operation, body, unique, from, to);
  }

  /// The name between the first and the second comma of the call that opens
  /// here.
  String? _secondArgumentName() {
    var depth = 0;
    for (var i = _index; i < _tokens.length - 2; i++) {
      final token = _tokens[i];
      if (token.isSymbol('(') || token.isSymbol('{')) depth++;
      if (token.isSymbol(')') || token.isSymbol('}')) depth--;
      if (depth == 0) return null;
      if (depth == 1 && token.isSymbol(',')) {
        final name = _tokens[i + 1];
        return name.kind == MathTokenKind.name && _tokens[i + 2].isSymbol(',')
            ? name.text
            : null;
      }
    }
    return null;
  }
}
