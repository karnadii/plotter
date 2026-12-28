import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/core/enums.dart';
import 'package:plotter/src/parsing/expression_parser.dart';
import 'package:plotter/src/parsing/implicit_resolution.dart';

void main() {
  group('ExpressionParser.defaultImplicitInference', () {
    test('rewrites `=` to `(lhs) - (rhs)`', () {
      final r = ExpressionParser.defaultImplicitInference('x^2 + y^2 = 9');
      expect(r.operator, ImplicitOperator.equals);
      expect(r.rewrittenExpression, '(x^2 + y^2) - (9)');
      expect(r.operatorExplicit, isTrue);
    });

    test('multi-char operators win over single-char prefixes', () {
      final le = ExpressionParser.defaultImplicitInference('y <= sin(x)');
      expect(le.operator, ImplicitOperator.lessEqual);
      expect(le.rewrittenExpression, '(y) - (sin(x))');

      final ge = ExpressionParser.defaultImplicitInference('y >= sin(x)');
      expect(ge.operator, ImplicitOperator.greaterEqual);
    });

    test('falls back when no operator is present', () {
      final r = ExpressionParser.defaultImplicitInference('x^2 + y^2');
      expect(r.operator, ImplicitOperator.equals);
      expect(r.rewrittenExpression, 'x^2 + y^2');
      expect(r.operatorExplicit, isFalse);
    });

    test('normalizes == to a single = rewrite', () {
      // `x == 0` is the same zero-contour as `x = 0`; normalize before
      // scanning so it rewrites instead of falling through with a
      // misleading "no explicit operator" warning.
      final r = ExpressionParser.defaultImplicitInference('x == 0');
      expect(r.operator, ImplicitOperator.equals);
      expect(r.rewrittenExpression, '(x) - (0)');
      expect(r.operatorExplicit, isTrue);
    });

    test('!= falls back with a warning instead of a garbage rewrite', () {
      // `x != 0` contains `=`: without the guard it splits into
      // `['x !', ' 0']` (length 2, accepted) and rewrites to garbage.
      // Not-equal has no contour representation, so warn.
      final r = ExpressionParser.defaultImplicitInference('x != 0');
      expect(r.operator, ImplicitOperator.equals);
      expect(r.rewrittenExpression, 'x != 0');
      expect(r.operatorExplicit, isFalse);
    });
  });

  group('ExpressionParser.resolveImplicit default impl', () {
    test('MathParser falls through to default inference', () {
      final parser = _RecordingParser();
      final r = parser.resolveImplicit('y <= sin(x)');
      expect(r.operator, ImplicitOperator.lessEqual);
      expect(r.rewrittenExpression, '(y) - (sin(x))');
      expect(r.operatorExplicit, isTrue);
    });

    test('hosts can override resolveImplicit to skip string detection', () {
      // A CAS-backed host that already classifies the operator
      // natively can return a fully-populated resolution without
      // re-running the default string sweep.
      final parser = _ClassifyingParser();
      final r = parser.resolveImplicit('y - sin(x)');
      expect(r.operator, ImplicitOperator.lessEqual);
      expect(r.rewrittenExpression, 'y - sin(x)');
      expect(r.operatorExplicit, isTrue);
    });

    test('hosts can pass the expression through unchanged', () {
      // A host with no relational-operator rewrite can opt into the
      // `= 0` fallback explicitly. The sampler will emit its own
      // diagnostic via the operatorExplicit flag.
      final parser = _PassThroughParser();
      final r = parser.resolveImplicit('x^2 + y^2');
      expect(r.operator, ImplicitOperator.equals);
      expect(r.rewrittenExpression, 'x^2 + y^2');
      expect(r.operatorExplicit, isFalse);
    });
  });
}

/// Minimal parser that does NOT classify operators natively — its
/// [resolveImplicit] delegates to the shared [ExpressionParser.defaultImplicitInference]
/// helper, the same path the production parser takes.
class _RecordingParser extends ExpressionParser {
  /// Stateless fake — generation pinned at 0 like the interface default.
  @override
  int get cacheGeneration => 0;

  @override
  bool get isReady => true;

  @override
  ValueListenable<bool> get readySignal => ExpressionParser.alwaysReady;

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) => double.nan;

  @override
  ImplicitResolution resolveImplicit(String expression) =>
      ExpressionParser.defaultImplicitInference(expression);
}

/// Host parser that classifies operators natively and returns a
/// pre-populated [ImplicitResolution] without re-running the
/// default string sweep.
class _ClassifyingParser extends ExpressionParser {
  /// Stateless fake — generation pinned at 0 like the interface default.
  @override
  int get cacheGeneration => 0;

  @override
  bool get isReady => true;

  @override
  ValueListenable<bool> get readySignal => ExpressionParser.alwaysReady;

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) => double.nan;

  @override
  ImplicitResolution resolveImplicit(String expression) => (
    operator: ImplicitOperator.lessEqual,
    rewrittenExpression: expression,
    operatorExplicit: true,
  );
}

/// Host parser with no relational-operator rewrite — passes the
/// expression through unchanged so the sampler falls back to its
/// implicit `= 0` default.
class _PassThroughParser extends ExpressionParser {
  /// Stateless fake — generation pinned at 0 like the interface default.
  @override
  int get cacheGeneration => 0;

  @override
  bool get isReady => true;

  @override
  ValueListenable<bool> get readySignal => ExpressionParser.alwaysReady;

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) => double.nan;

  @override
  ImplicitResolution resolveImplicit(String expression) => (
    operator: ImplicitOperator.equals,
    rewrittenExpression: expression,
    operatorExplicit: false,
  );
}
