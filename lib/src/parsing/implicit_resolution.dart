import '../core/enums.dart';

/// Result of classifying an implicit-series expression into an operator
/// plus a string the parser can evaluate.
///
/// Returned by [ExpressionParser.resolveImplicit] and consumed by
/// `CurveSampling.sampleImplicit`. Carries the typed [ImplicitOperator],
/// the rewritten expression string the parser will actually evaluate, and
/// a flag telling the caller whether an operator was actually detected in
/// the input.
///
/// The `operatorExplicit` flag is `false` when the input contained no
/// recognized operator and the caller is falling back to the implicit
/// `= 0` default; samplers use this to emit the user-facing
/// "no explicit operator" diagnostic.
typedef ImplicitResolution = ({
  /// The classified operator as an [ImplicitOperator]. Defaults to
  /// [ImplicitOperator.equals] when no operator was detected.
  ImplicitOperator operator,

  /// The expression string to feed back into `parser.evaluate`.
  /// May equal the input unchanged when no rewrite was needed.
  String rewrittenExpression,

  /// True when [operator] was found in the input. False means the
  /// caller is falling back to the implicit `= 0` default.
  bool operatorExplicit,
});

/// Default string-based operator detection for implicit series.
///
/// Used by the [ExpressionParser.resolveImplicit] default
/// implementation; parsers with a real grammar are expected to override
/// `resolveImplicit` and either classify operators natively or pass the
/// expression through unchanged when no operator is present.
///
/// Multi-character operators (`<=`, `>=`) are checked before their
/// single-character prefixes so they win over `<` / `>` / `=`. When
/// an operator is found and the input splits into exactly two parts,
/// the result is `(lhs) - (rhs)` so the implicit contour sits at the
/// zero-crossing. A malformed split (e.g. `x == 0`, which splits on
/// the single `=` into three parts) falls through to the no-operator
/// fallback so the caller can emit the user-facing warning instead of
/// silently rendering a blank plot.
ImplicitResolution inferImplicitRelation(String expression) {
  // `!=` contains `=` — without this guard `x != 0` splits into
  // `['x !', ' 0']` (length 2, accepted) and rewrites to garbage.
  // Not-equal has no contour representation, so fall through to the
  // no-operator fallback, which warns instead of rendering silently.
  if (expression.contains('!=')) {
    return (
      operator: ImplicitOperator.equals,
      rewrittenExpression: expression,
      operatorExplicit: false,
    );
  }
  // `==` splits on single `=` into three parts and would also fall
  // through; normalize it to a single `=` first (same zero-contour).
  final normalized = expression.replaceAll('==', '=');
  const operators = [
    ('<=', ImplicitOperator.lessEqual),
    ('>=', ImplicitOperator.greaterEqual),
    ('<', ImplicitOperator.less),
    ('>', ImplicitOperator.greater),
    ('=', ImplicitOperator.equals),
  ];
  for (final (token, op) in operators) {
    if (normalized.contains(token)) {
      final parts = normalized.split(token);
      if (parts.length == 2) {
        final left = parts[0].trim();
        final right = parts[1].trim();
        return (
          operator: op,
          rewrittenExpression: '($left) - ($right)',
          operatorExplicit: true,
        );
      }
    }
  }
  return (
    operator: ImplicitOperator.equals,
    rewrittenExpression: expression,
    operatorExplicit: false,
  );
}
