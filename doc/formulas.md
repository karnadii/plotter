# Formulas

Every curve and every coordinate that takes a string is a formula, for instance
`FunctionSeries(expression: 'a * sin(2x)')`. This page lists what `MathParser`,
the default parser, understands, and shows how to replace it.

## Writing a formula

| Write | Meaning |
|---|---|
| `2x`, `3(x+1)`, `(x+1)(x-1)`, `2sin(x)` | multiplication without a sign |
| `x^2`, `x**2`, `x²` | powers; `-x^2` is `-(x^2)` and `2^3^2` is `2^(3^2)` |
| `√x`, `√(x+1)`, <code>&#124;x&#124;</code>, `5!` | square root, absolute value, factorial |
| `·`, `×`, `÷`, `−`, `≤`, `≥`, `≠`, `π`, `θ`, `∞` | the same as `*`, `*`, `/`, `-`, `<=`, `>=`, `!=`, `pi`, `theta`, `infinity` |
| `sin(x)`, `sin x`, `sin 2x` | function calls |
| `sin^2(x)`, `sin^-1(x)` | `(sin(x))^2` and `asin(x)` |
| `pi`, `e`, `infinity` | constants |
| `1.5e-3`, `.5` | numbers |

A function's variable is `x`. In a parametric or polar curve it is `t` or
`theta`. `variable:` picks another name:

```dart
FunctionSeries(expression: 'u^2', variable: 'u');
```

### Cases and conditions

```dart
FunctionSeries(expression: '{x < 0: -x; x}');            // or `else: x`
FunctionSeries(expression: '{x < 0: 1; x < 2: 5}');      // nothing from 2 on
FunctionSeries(expression: 'x^2 {x > 0}');               // a part of a curve
FunctionSeries(expression: 'if(x > 0, x, 0)');
```

`<`, `<=`, `>`, `>=`, `==` and `!=` give 1 where they hold and 0 elsewhere, and
so do `and`, `or` and `not`. Chains like `0 < x <= 2` work as on paper.

### Calculus

| Write | Meaning |
|---|---|
| `deriv(x^3, x)` | the derivative, `3x^2`. It is exact, except that `gamma`, `factorial`, `mod` and a function of several arguments are measured between two close points |
| `integral(sin(t), t, 0, x)` | the integral over `t` from 0 to `x` |
| `sum(1/k^2, k, 1, 20)`, `product(k, k, 1, 5)` | over whole numbers, both ends included |

The variable of an `integral`, `sum` or `product` belongs to that call alone,
so it can have the name of a parameter.

### Functions

| Group | Names |
|---|---|
| Trigonometry | `sin` `cos` `tan` `sec` `csc` `cot`, `asin` `acos` `atan` `asec` `acsc` `acot`, `atan2(y, x)` |
| Hyperbolic | `sinh` `cosh` `tanh` `sech` `csch` `coth`, `asinh` `acosh` `atanh` `asech` `acsch` `acoth` |
| Powers and logarithms | `exp` `ln` `log(x)` `log(base, x)` `log2` `log10` `sqrt` `cbrt` `nrt(n, x)` |
| Rounding | `floor` `ceil` `trunc` `frac` `round(x)` `round(x, digits)` |
| Choosing | `abs` `sign` `min` `max` `clamp(x, low, high)` `hypot` |
| Whole numbers | `mod(a, b)` `gcd` `lcm` `factorial` `nCr(n, k)` `nPr(n, k)` |
| Special | `gamma` `erf` |

`arcsin`, `arcosh`, `sgn`, `ceiling` and similar spellings work as well. Angles
are in radians. **`log(x)` is the natural logarithm**, the same as `ln(x)`;
write `log10(x)` for the decimal one.

A value that does not exist, such as `sqrt(-1)` or `ln(0)`, leaves a gap in the
curve. Nothing throws.

## Parameters

Any other name is a parameter. Give its value to the plot:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'a * sin(b x)')]),
  parameters: PlotParameters({'a': 2, 'b': 0.5}),
);
```

A name can hold letters, digits and `_`, so write `a*b` or `a b` for a product
and not `ab`. A curve with a name that has no value stays empty, and
[`controller.diagnostic`](sampling.md#why-a-series-is-missing) says which name it
is.

## Your own functions

```dart
final parser = MathParser()
  ..defineFunction('f', body: 'x^2 + a')
  ..defineFunction('g', body: 'f(x - 1) * k', parameters: ['x', 'k']);

Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'g(x, 2)')]),
  parameters: PlotParameters({'a': 1}),
  sampler: SyncExpressionSampler(parser: parser),
);
```

A body can use other functions of yours and any plot parameter. A function that
calls itself gives no value. `clearFunctions()` removes them all. The plot
notices a changed definition with the next frame.

## Checking what a person types

`inspect` reads a formula without evaluating it, and says in words what is
wrong and where:

```dart
switch (parser.inspect('2 * (x + 1')) {
  case InvalidExpression(:final message, :final offset):
    print('$message ($offset)');
  case ValidExpression(:final normalized, :final variables):
    print('$normalized uses $variables');
  case null:
    break;
}
```

`normalized` is one fixed spelling, so `2x` and `2 * x` give the same text. Use
it as the key of a cache of your own. A plot with a mistake in a formula also
tells you through `controller.diagnostic`, see
[why a series is missing](sampling.md#why-a-series-is-missing).

`MathParser.functionNames` lists the functions, for a completion menu.

## Another parser

Extend `ExpressionParser` for another language, a computer algebra system or a
JavaScript engine. Only `evaluate` is required:

```dart
class SawParser extends ExpressionParser {
  final MathParser _formulas = MathParser();

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) => expression == 'saw'
      ? x - x.floorToDouble()
      : _formulas.evaluate(expression, x, parameters);
}

Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'saw')]),
  sampler: SyncExpressionSampler(parser: SawParser()),
);
```

`x` is the value of the curve's own variable, whatever its name. Return
`double.nan` where there is no value.

| Override | When |
|---|---|
| `evaluateMany` | the engine can work on a list of values at once, which is much faster |
| `inspect` | the engine can say what is wrong with a formula |
| `resolveImplicit` | an `ImplicitSeries` uses a notation other than `=`, `<`, `<=`, `>`, `>=` |
| `isReady`, `readySignal` | the engine computes in the background. The plot samples again when the signal turns true |
| `cacheGeneration` | the same formula can start to give other values. Change the number then |

An engine that answers with a `Future` does not fit here; use
[`BatchSampling`](sampling.md) instead.

`MathParser` keeps 200 formulas ready. Raise that with
`MathParser(maxCachedExpressions: 1000)` for a plot that switches between more
of them in every frame.
