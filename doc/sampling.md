# Sampling

A sampler turns series into points to draw. The default, `SyncExpressionSampler`,
does this with formulas and needs no setup. This guide is for calculating with an
engine of your own, and for finding out why a series is missing.

For a function of your own in formulas, or another parser, see
[Formulas](formulas.md). That is less work than a sampler.

## A sampler of your own

```dart
class MySampler implements PlotSampler {
  @override
  Future<PlotFrame> sample(PlotSampleRequest request) async {
    // request.spec.series, request.parameters, request.panZoom, request.size
    final series = <SampledSeries>[];
    return PlotFrame(series: series, revision: request.revision);
  }
}

Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  sampler: MySampler(),
)
```

- Return one sampled series for each series of the request, in the same order.
- The work may take a while and may run in an isolate. The plot shows the frame of
  the newest request and ignores older ones.
- `request.phase` is `PlotSamplingPhase.interactive` while something moves. Answer
  quickly then, and exactly when it is `settled`.
- An error that you throw reaches `controller.signals.diagnostic`.
- The plot never closes your sampler. If it holds something, close it yourself.
- Keep one sampler while the widget lives. A new one makes the plot sample again.

## Calculate elsewhere, draw here

`BatchSampling` asks your engine only for values. It works out which values it needs,
and makes lines, gaps and grids of them:

```dart
Future<List<double>> evaluate(String expression, List<double> xs) async =>
    [for (final x in xs) math.sin(x)]; // your engine

final sample = await BatchSampling.sampleFunctionAsync(
  ctx: PlotRenderContext(config, const PanZoom(), const Size(400, 300)),
  series: FunctionSeries(expression: 'sin(x)'),
  parameters: PlotParameters.empty,
  evalBatch: (expression, xs) async =>
      BatchEvaluationSuccess(await evaluate(expression, xs)),
);
```

There is a method for functions, parametric and polar curves, heatmaps, vector fields
and slope fields, each with `Async` and `Sync` at the end. Grids are asked for one row
at a time: `x` changes along the row, and `y` is among the parameters.

Answer with a `BatchEvaluationSuccess`, or with what went wrong and the values that
you do have. What is missing becomes a gap.

`PlotMath` has the calculations that the plot itself uses, such as `brentRoot` for a
root between two points and `goldenSectionExtremum` for a maximum.

## Equations and inequalities

An `ImplicitSeries` takes a relation between `x` and `y` as one text:

```dart
ImplicitSeries(expression: 'x^2 + y^2 = 9');
ImplicitSeries(expression: 'y - sin(x)', label: 'y = sin(x)'); // = 0
ImplicitSeries(expression: 'sin(x) + cos(y) <= 0', label: 'region');
ImplicitSeries(expression: '1 < x^2 + y^2 <= 4'); // a ring
```

or in parts, if your app has already taken it apart:

```dart
ImplicitSeries(
  lhsExpression: 'x*x + y*y',
  rhsExpression: '25',
  operator: ImplicitOperator.equals,
)
```

## Why a series is missing

A formula without a value at some place, such as `ln(-1)`, leaves a gap there. That is
normal and reports nothing. When a series can't be drawn, or only a part of it,
`PlotFrame.diagnostic` says why. In a `Plot`, listen to
`controller.signals.diagnostic`.

| `PlotFrameFailureCause` | What happened |
|---|---|
| `expressionInvalid` | A formula can't be read, or uses a name that has no value |
| `rangeDegenerate` | A curve ends before it starts, or its bounds aren't numbers |
| `missingRenderer` | Nothing knows how to draw a series of yours |
| `samplerThrew` | Your sampler threw an error, which is in `error` and `stackTrace` |
| `trajectoryBudgetExhausted` | The lines of a slope field stopped early. They are still drawn |
| `engineFault`, `unknown` | What a batch engine of yours reported |

Go by the `cause`. The `message` is for people and can change.

```dart
String? messageFor(PlotFrame frame) {
  final diagnostic = frame.diagnostic;
  return switch (diagnostic?.cause) {
    null => null,
    // The lines are there up to where the sampler stopped.
    PlotFrameFailureCause.trajectoryBudgetExhausted => null,
    PlotFrameFailureCause.rangeDegenerate => 'This curve has no length.',
    _ => diagnostic!.message,
  };
}
```

`PlotFrame.status` is `complete`, `partial` when something is left to draw, or `error`
when nothing is.

## Lists and maps

`PlotSpec` and `PlotParameters` are compared by what is in them, so don't change a
list or a map after you gave it to one. `PlotSpec.from(list)` and
`PlotParameters.from(map)` make a copy.

## Next

- [Series types →](series.md)
- [Controller →](controller.md)
