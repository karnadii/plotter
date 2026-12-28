# Export

`toPng` makes a picture of what the plot shows now:

```dart
final bytes = await controller.toPng(
  size: const Size(600, 400),
  devicePixelRatio: 3,
  legend: PlotImageLegend.below,
);
```

`size` says how much fits into the picture, and `devicePixelRatio` how sharp it is: this
one has 1800 × 1200 pixels, with texts as large as on a plot of 600 × 400. Without a
`size`, the picture is as large as the plot on the screen.

`toImage` takes the same and gives a `ui.Image`, which you `dispose()` when you are done.

## The legend and the color scales

A picture has no legend unless you say where it goes:

| `legend:` | |
|---|---|
| `PlotImageLegend.none` | there is none |
| `PlotImageLegend.inside` | on the plot, where `LegendStyle.position` puts it on the screen |
| `PlotImageLegend.below` | below the plot, which gets the rest of the picture |

It names every series with its dashes, its marker or its color, and shows the scale of a
heatmap and of a vector field with `magnitudeColors`. A series that is hidden or has
`showInLegend: false` isn't in it. The names and numbers are in the language of the plot,
and the rest is as `PlotTheme.legend` says; only `showLegend` makes no difference here, so
a plot without a legend can have a picture with one.

A picture can't scroll. A legend that is too long gets more columns, and is made smaller
where that isn't enough.

## For paper

Give the picture a theme of its own, and the plot on the screen stays as it is:

```dart
final bytes = await controller.toPng(
  size: const Size(600, 400),
  devicePixelRatio: 4,
  legend: PlotImageLegend.below,
  theme: PlotTheme.print(),
);
```

`PlotTheme.print()` is black on white. Its series colors are dark enough for paper, and
two that follow each other also differ in a print without color. For more than about five
curves, or for readers who see fewer colors, give the lines a `dashPattern` as well. A
series with a `color` of its own keeps it, also when that is a light one for a dark plot.

## Without a widget

`PlotToImage` makes the same pictures from a `PlotSpec`, for a list of thumbnails or a
report:

```dart
final bytes = await PlotToImage.toPng(
  spec: PlotSpec(series: [
    FunctionSeries(expression: 'sin(x)', label: 'Sine'),
  ]),
  config: ResolvedConfig(
    viewport: const ViewportSpec(xMin: -5, xMax: 5, yMin: -2, yMax: 2),
    theme: PlotTheme.print(),
  ),
  panZoom: const PanZoom(),
  sampler: SyncExpressionSampler(),
  size: const Size(600, 400),
  devicePixelRatio: 3,
  legend: PlotImageLegend.inside,
);
```

Bounds that the viewport leaves out are fitted to the data. `toImageProvider` gives the
picture to an `Image` widget.

## Good to know

- The picture has the background, the grid, the axes, the title and all visible series.
  What is a widget on the screen isn't in it: the buttons, the readout, texts and
  annotations drawn by a `latexBuilder`, a `legendLabelBuilder`, and overlays of your own.
- Nothing in it is highlighted. For a picture of one series, make a `PlotSpec` with only
  that one.
- A screen reader can't read a picture. Give the `Image` a `semanticLabel` that says what
  it shows.
- `controller.toPng` throws a `StateError` before the plot is there, and an
  `ArgumentError` for a size that isn't finite and positive. How large a picture can be
  depends on the device.
- `toPng` returns `null` only when Flutter's encoder gives nothing. What goes wrong while
  sampling reaches you as an exception.

## Next

- [Controller →](controller.md) — the `PlotController` verbs behind export
