# Getting started

## Install

Add `plotter` to `pubspec.yaml`:

```yaml
dependencies:
  plotter: ^1.0.0-rc.1
```

Then `flutter pub get`.

**Requirements:** Flutter 3.47 or newer (Dart 3.13). The package is
developed and tested against Flutter 3.50.2; see the repository's
[`.tool-versions`](../.tool-versions).

## Hello world

```dart
import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

void main() => runApp(const MaterialApp(home: Scaffold(body: _Demo())));

class _Demo extends StatelessWidget {
  const _Demo();
  @override
  Widget build(BuildContext context) {
    return Plot(
      spec: PlotSpec(series: [
        FunctionSeries(expression: 'sin(x)'),
        FunctionSeries(expression: 'cos(x)', color: Colors.red),
      ]),
    );
  }
}
```

`Plot` is a normal Flutter widget. Wrap it in `Scaffold`, `SizedBox`,
`AspectRatio`, or whatever layout you need.

## PlotSpec

`PlotSpec` wraps the list of series. Pass at least one series.

```dart
Plot(
  spec: PlotSpec(series: [
    FunctionSeries(expression: 'x^2'),
    FunctionSeries(expression: 'x^3', color: Colors.blue, label: 'Cubic'),
  ]),
)
```

## Expressions

Formulas read as they are written by hand: `2x`, `x²`, `sin 2x`, `|x|`,
`{x < 0: -x; x}`, `deriv(x^3, x)`. [Formulas](formulas.md) has the whole list,
and shows how to add functions of your own or plug in another parser.

## Parameters

Inject named numeric constants into expressions with `PlotParameters`:

```dart
Plot(
  spec: PlotSpec(series: [
    FunctionSeries(expression: 'a * sin(b * x)'),
  ]),
  parameters: const PlotParameters({
    'a': 2.0,
    'b': 0.5,
  }),
)
```

Bind `a`/`b` to sliders, animation controllers, or a stateful widget
and the curve updates on the next sample. See
[Interactivity → Draggable parameters](interactivity.md#draggable-parameters) for
in-canvas binding.

`PlotParameters` and `PlotSpec` are value types used in frame-cache keys, so
treat them as immutable after construction. When you already have a map or
series list that callers may keep mutating, use the defensive-copy factories:
`PlotParameters.from(map)` and `PlotSpec.from(series)`. The `const empty`
instances remain available for the common empty case.

## Which part is shown

Without a `viewport`, a plot picks the view by its series:

- Data and shapes are shown whole, with some room around them.
- A function gets the usual view around the origin, from -10 to 10. When it is
  not seen well there, as `100*sin(x)` or `x^2 + 50`, the y axis follows its
  values. A pole such as the one of `1/x` does not flatten the curve.
- A log axis follows the decades of the data.

`ViewportSpec` says what you want to decide yourself. A bound that you leave out
still follows the series:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'x^2')]),
  viewport: const ViewportSpec(xMin: 0, xMax: 5), // y runs from 0 to 25
)
```

| Viewport | Shows |
|---|---|
| none | what fits the series |
| `ViewportSpec(xMin: 0, xMax: 24)` | this x range, and the y range that goes with it |
| `ViewportSpec(yMin: 0)` | a y axis that starts at 0 |
| `ViewportSpec(xMin: 0, xMax: 5, yMin: 0, yMax: 5)` | exactly this |
| `ViewportSpec.square(10)` | -10 to 10 on both axes |

`lockAspectRatio` makes one unit equally long on both axes, so that a circle is
round. Left out, shapes and functions around the origin get equal units, and
data fills the plot. With equal units one axis can show more than the bounds.

The view is fitted once, and again when the series, the bounds or the scale
change. It stays as it is while `parameters` change, so a slider does not move
the axes. From there on the user can pan and zoom within
`PlotInteraction.minZoom` and `maxZoom` (0.1 to 50). The Home button shows all
the data, and Reset goes back. A view that someone zoomed or moved stays where it is
when the series change.

## PlotInteraction

Default `PlotInteraction` enables pan, zoom, crosshair, snap-to-curve, and
keyboard. Override individual flags:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  interaction: PlotInteraction(
    enableZoom: true,
    enableZoomToRect: true,
    enableScrollZoom: true,
    enableCrosshair: true,
    enableSnapToCurve: true,
    enableSnapToGrid: false,
    minZoom: 0.1,
    maxZoom: 50,
  ),
)
```

What readers can do (the `?` in the dock opens the same list, with only what
the plot allows and what their device has):

| | Touch | Mouse | Keyboard |
|---|---|---|---|
| Move the view | Drag | Drag | Arrow keys |
| Zoom | Pinch | Scroll | `+` / `-` |
| Zoom to an area | | Shift + drag | |
| Reset the view | Double-tap | Double-click | `R` |
| Select a curve or point | Tap | Click | `[` / `]` |
| Select more than one, with [`enableMultiSelect`](interactivity.md#selecting-several-series) | Tap each | Shift + click | `Enter` on the rows of the legend |
| Undo / redo | | | `Ctrl/Cmd + Z` / `Ctrl/Cmd + Shift + Z` |
| Move a point | Drag it | Drag it | `Tab` to it, then the arrow keys |
| Help | | | `?`, `Esc` closes it |

## Multi-axis

Plot two series on different Y-axes:

```dart
Plot(
  spec: PlotSpec(series: [
    FunctionSeries(expression: 'x^2', yAxis: YAxisSide.left),
    FunctionSeries(expression: 'x * 100', yAxis: YAxisSide.right),
  ]),
  rightYAxis: SecondaryAxisSpec(yMin: 0, yMax: 100),
)
```

See [Styling](styling.md#multi-axis) for axis labelling.

## Style default

`theme` is optional. Without one, the plot takes its colors from the app's
`ThemeData`, so it follows light and dark mode. Pass `PlotTheme.light()` or
`PlotTheme.dark()` for a look that stays the same in every app. See
[Styling](styling.md) for everything a theme holds.

## Next

- [Series types →](series.md) — function, parametric, polar, implicit, data
- [Styling, axes, themes →](styling.md)
- [Annotations →](annotations.md) — static overlays, LaTeX labels
- [Interactivity →](interactivity.md) — drag, keyboard, undo, POI
- [Controller →](controller.md) — imperative verbs, viewport state

## StaticPlot

For thumbnails, lists and reports that nobody has to touch. `StaticPlot` draws the
same picture without gestures, a controller or buttons, which makes it lighter:

```dart
StaticPlot(
  spec: PlotSpec(series: [
    FunctionSeries(expression: 'a * sin(x)'),
  ]),
  parameters: const PlotParameters({'a': 2.0}),
)
```

It takes the same settings as `Plot`, except for what is interactive: `controller`,
`interaction`, `initialPanZoom`, `draggablePoints`, `tool`, `dockItems` and
`overlays`. No series is ever highlighted in it.

## SeriesTraceAnimation

A `ParametricSeries` that draws itself over a pale line of the whole curve:

```dart
SeriesTraceAnimation(
  series: ParametricSeries(
    xExpression: 'cos(3 * t)',
    yExpression: 'sin(2 * t)',
  ),
  tStart: 0,
  tEnd: 6 * pi,
  duration: Duration(seconds: 4),
)
```

| Field | Default | Notes |
|---|---|---|
| `series` | required | Must be `ParametricSeries` |
| `tStart` | required | `t` value at phase 0 |
| `tEnd` | required | `t` value at phase 1 (asserted `> tStart`) |
| `duration` | 4 seconds | One forward pass duration |
| `reverse` | `true` | Goes back the same way when `true`, starts again when `false` |
| `playing` | `true` | Stops where it is when `false` |
| `theme`, `viewport`, `interaction`, `parameters` | | The same as in a `Plot` |
| `shadowColor` | `series.color.withValues(alpha: 0.15)` | Shadow stroke color |
| `activeColor` | `series.color` | Active curve stroke color |

## Animating data-series transforms

Plotter does not own an animation timer. Drive `DataSeriesTransform` from the
host's `AnimationController`; Flutter's ticker stays synchronized with the
display refresh rate and multiple plots remain independently schedulable.

```dart
class RotatingShape extends StatefulWidget {
  const RotatingShape({super.key});
  @override
  State<RotatingShape> createState() => _RotatingShapeState();
}

class _RotatingShapeState extends State<RotatingShape>
    with SingleTickerProviderStateMixin {
  late final AnimationController animation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (context, _) => Plot(
      spec: PlotSpec(
        series: [
          DataSeries(
            data: const [Offset(0, 0), Offset(4, 0), Offset(2, 3)],
            closed: true,
            filled: true,
            transform: DataSeriesTransform(
              rotation: animation.value * 2 * pi,
            ),
          ),
        ],
      ),
      viewport: const ViewportSpec.square(10),
    ),
  );
}
```

Give all four bounds while you animate the scale or rotation of a data series,
because each step is a new series that would be fitted again. `DataSeries` sampling is synchronous and an
identity transform reuses the original point list; expression-backed function,
parametric, and polar series may still use asynchronous custom samplers.

## Animated parameters (sliders)

For Desmos-style animated plots, `ParameterAnimation` binds an
externally-owned `Animation<double>` to a set of named parameters
and rebuilds the inner `Plot` on each tick with fresh
`PlotParameters`. Plotter does **not** own the animation source —
the host keeps full control of mode (`repeat(reverse: true)`,
`stop()`, `forward(from: …)`), speed (`controller.duration`), and
the slider UI.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

class AnimatedDemo extends StatefulWidget {
  const AnimatedDemo({super.key});
  @override
  State<AnimatedDemo> createState() => _AnimatedDemoState();
}

class _AnimatedDemoState extends State<AnimatedDemo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ParameterAnimation(
      animation: _controller,
      parameters: const [
        AnimatedParameter(name: 'a', min: 0, max: 10, reverse: true),
        AnimatedParameter(
          name: 'b',
          min: 1,
          max: 5,
          reverse: true,
          phaseOffset: 0.25,
        ),
      ],
      builder: (params) => Plot(
        spec: PlotSpec(
          series: [
            FunctionSeries(expression: 'sin(a * x) + cos(b * x)'),
          ],
        ),
        parameters: params,
      ),
    );
  }
}
```

The animation value `t ∈ [0, 1]` is mapped to each parameter's
`[min, max]` range, with an optional `phaseOffset ∈ [0, 1)` to
stagger multiple parameters so the curve stays in motion. With
`reverse` a value goes to `max` and back within one cycle. A host that
moves the controller by hand sees the values follow at once.
[Animation](animation.md) has more, also about people who asked for less
motion.

The *Animated Parameters* page of the [example](../example) adds sliders and a pause
button.
