# Annotations

Static overlays drawn on top of the data and data-driven label series.
Five built-in annotation types. `PlotAnnotation` is open, so hosts can add their own
(see `PlotRenderers.withAnnotation`):

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'x^2')]),
  annotations: const [
    PointAnnotation(x: 2, y: 4, color: Colors.red, label: 'Apex'),
    VerticalLineAnnotation(x: 2, color: Colors.red),
    HorizontalLineAnnotation(y: 4, color: Colors.red),
    TextAnnotation(x: 3, y: 5, text: 'f(2) = 4'),
  ],
)
```

`PointAnnotation` draws a marker; `VerticalLineAnnotation` and
`HorizontalLineAnnotation` draw reference lines; `TextAnnotation` draws
text, with its own `textStyle` and an `offset` in pixels. All of them take a `color`,
and the point and the lines an optional `label` with a `labelStyle`.
`LatexAnnotation` is drawn through `Plot.latexBuilder`.

Annotations are not interactive. They are drawn above the series and under the
crosshair.

### Rotation

`TextAnnotation`, `TextSeries`, and `LatexAnnotation` all support a
`rotation: double` field (radians, clockwise; same direction as
`ImageSeries.rotation` and Flutter's `Transform.rotate`). Default `0.0`.

`TextSeries.substitutions` replaces `${key}` markers with parameter values.
Integer-looking values print without decimals; non-finite values render as
`∞`, `-∞` or `NaN` (never as an integer conversion error).

```dart
TextAnnotation(
  x: 0, y: 0,
  text: 'peak',
  rotation: math.pi / 4, // 45° clockwise
)
```

The pivot rule is the same across all three:

| Type | Pivot |
|---|---|
| `TextAnnotation` | World `(x, y)` + `offset` |
| `TextSeries` | The textAlign anchor point |
| `LatexAnnotation` | World `(x, y)` + `offset` |

For a `LatexAnnotation` the whole formula turns, as one box. Text that follows a curve
isn't supported.

### LaTeX annotations

For rendered math labels (`f(x) = \frac{\sin x}{x}`), use
`LatexAnnotation` (put it in `annotations` like any other annotation)
together with `Plot.latexBuilder`. The app brings the package that draws LaTeX, here
`Math.tex` from [`flutter_math_fork`](https://pub.dev/packages/flutter_math_fork).

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)/x')]),
  annotations: const [
    LatexAnnotation(
      x: 0,
      y: 1,
      latex: r'\lim_{x \to 0} \frac{\sin x}{x} = 1',
      offset: Offset(8, -8),
      fontSize: 18,
    ),
  ],
  latexBuilder: (context, a) => Math.tex(
    a.latex,
    textStyle: TextStyle(fontSize: a.fontSize, color: a.color),
  ),
)
```

The plot calls `latexBuilder` for each annotation whenever the view changes, so keep it
cheap. An annotation stays at its place in the data while the plot moves and zooms.

Any widget works, so you can use another LaTeX package.

### Halos for contrast against data

A `TextAnnotation` has a halo in the background color of the plot, so that it can be
read on top of a curve. For LaTeX, set `haloColor` and let the builder draw it, for
example as a box behind the formula:

```dart
Plot(
  spec: spec,
  annotations: const [
    LatexAnnotation(
      x: 0,
      y: 1,
      latex: r'\lim_{x \to 0} \frac{\sin x}{x} = 1',
      haloColor: Colors.white,
    ),
  ],
  latexBuilder: (context, annotation) => ColoredBox(
    color: annotation.haloColor ?? Colors.transparent,
    child: Math.tex(
      annotation.latex,
      textStyle: TextStyle(color: annotation.color),
    ),
  ),
)
```

Plotter only passes on `haloColor` and `haloWidth`. How the halo looks is up to the
builder. The LaTeX example of the gallery draws one around each glyph.

### LaTeX `TextSeries` (data-driven labels)

`TextSeries` is the data-series sibling of `TextAnnotation` — it
shows up in the series list, participates in legend / tap-to-dim, and
its `position` comes from a `PlotPoint` (`PlotPoint('a', 'b')`) so the label can
follow a parameter (e.g. drag a `DraggablePoint` and the label moves
with it).

By default `TextSeries` draws plain text on the canvas. Set `widgetOverlay: true` to opt into a widget overlay at the
sampled `(x, y)`, and supply the widget with `Plot.textSeriesBuilder`
(or `StaticPlot.textSeriesBuilder`) — like
`latexBuilder`.

```dart
Plot(
  spec: PlotSpec(series: [
    TextSeries(
      text: r'\frac{\sin x}{x}',
      position: PlotPoint('0', '1.2'),
      fontSize: 18,
      textAlign: TextAlign.center,
      widgetOverlay: true,
    ),
  ]),
  textSeriesBuilder: (context, s) => Math.tex(
    s.text,
    textStyle: TextStyle(fontSize: s.fontSize, color: s.style?.color),
  ),
)
```

The plot takes care of `textAlign`, so the builder returns just the content. Taps and
drags go through the widget to the plot. It is built again whenever the view or a
parameter changes, and so stays at its place.

### LaTeX legend labels

With `Plot.legendLabelBuilder`, the legend uses your widget instead of `Text(series.label)` for
every row. Tap-to-dim, swatch colors, and the heatmap/vector-field
color scales keep working — only the label text is replaced.

```dart
Plot(
  spec: PlotSpec(series: [
    FunctionSeries(expression: 'sin(x)/x', label: r'\frac{\sin x}{x}'),
  ]),
  legendLabelBuilder: (context, series, label) => Math.tex(
    label,
    textStyle: const TextStyle(fontSize: 13),
  ),
)
```

## Custom annotation kinds

`PlotAnnotation` is an open `abstract class`. Define your own annotation type
and give the plot a canvas painter for it; the built-in annotation renderer
leaves unknown kinds to the plot's `PlotRenderers`:

```dart
class MyMark extends PlotAnnotation {
  const MyMark(this.x, this.y);
  final double x, y;
  @override
  List<Object?> get props => [x, y];
}

Plot(
  spec: spec,
  annotations: const [MyMark(0, 0)],
  renderers: PlotRenderers().withAnnotation<MyMark>((canvas, ctx, mark) {
    // draw with canvas + ctx.mapX / ctx.mapYForAxis
  }),
)
```

The painter belongs to that plot only, so two plots can draw the same kind
differently. A custom annotation with no painter is skipped. Built-in
annotation kinds keep their dedicated canvas path, though a painter registered
for a built-in type overrides it on that plot.

## Next

- [Interactivity →](interactivity.md) — drag, keyboard, undo, POI
- [Overlays →](overlays.md) — dock items, custom overlays, positioning
