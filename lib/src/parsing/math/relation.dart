import '../../core/enums.dart';
import '../implicit_resolution.dart';
import 'lexer.dart';

const Map<String, ImplicitOperator> _operators = {
  '=': ImplicitOperator.equals,
  '==': ImplicitOperator.equals,
  '<': ImplicitOperator.less,
  '<=': ImplicitOperator.lessEqual,
  '>': ImplicitOperator.greater,
  '>=': ImplicitOperator.greaterEqual,
};

/// Splits an equation or inequality into one formula and its relation to 0.
///
/// `y > x^2` becomes `(y) - (x^2)` above 0. A chain such as
/// `1 < x^2 + y^2 < 4` holds where the greatest of its differences is below 0.
/// Relations inside brackets belong to the formula and stay in it.
ImplicitResolution splitRelation(String source) {
  final ImplicitResolution unsplit = (
    operator: ImplicitOperator.equals,
    rewrittenExpression: source,
    operatorExplicit: false,
  );
  final List<MathToken> tokens;
  try {
    tokens = tokenize(source);
  } on FormatException {
    return unsplit;
  }
  final sides = <String>[];
  final operators = <ImplicitOperator>[];
  var depth = 0;
  var start = 0;
  for (final (i, token) in tokens.indexed) {
    if (token.isSymbol('(') || token.isSymbol('{')) depth++;
    if (token.isSymbol(')') || token.isSymbol('}')) depth--;
    if (depth != 0 || token.kind != MathTokenKind.symbol) continue;
    if (token.text == '!=') return unsplit;
    final operator = _operators[token.text];
    if (operator == null) continue;
    operators.add(operator);
    sides.add(source.substring(start, token.offset).trim());
    start = tokens[i + 1].offset;
  }
  sides.add(source.substring(start).trim());
  if (operators.isEmpty || sides.contains('')) return unsplit;

  final differences = [
    for (var i = 0; i < operators.length; i++)
      '(${sides[i]}) - (${sides[i + 1]})',
  ];
  if (operators.length == 1) {
    return (
      operator: operators.single,
      rewrittenExpression: differences.single,
      operatorExplicit: true,
    );
  }
  const falling = {ImplicitOperator.greater, ImplicitOperator.greaterEqual};
  const rising = {ImplicitOperator.less, ImplicitOperator.lessEqual};
  final isRising = operators.every(rising.contains);
  if (!isRising && !operators.every(falling.contains)) return unsplit;
  // The edge is drawn as part of the region when any of its parts is.
  final operator = operators.firstWhere(
    (o) =>
        o == ImplicitOperator.lessEqual || o == ImplicitOperator.greaterEqual,
    orElse: () => operators.first,
  );
  return (
    operator: operator,
    rewrittenExpression:
        '${isRising ? 'max' : 'min'}(${differences.join(', ')})',
    operatorExplicit: true,
  );
}
