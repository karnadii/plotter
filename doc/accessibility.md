# Accessibility

A `Plot` works with a screen reader, a keyboard, large and bold text without any
setup.

## Screen readers

- A plot is one thing with a name: its title. After that come the part of the plane
  that it shows, with the titles of the axes, and up to eight of its series, with the
  count of the others.
- It has actions: to the next or the previous point of interest, to move the view, and
  to zoom. The new view is read out.
- A point of interest is read out as soon as it is selected, with its kind, its place
  and its series: "Root at (-2, 0), x^2 - 4".
- A draggable point has its label as its name, its place, and actions that move it. So
  has an image with `interactive: true`.
- The legend says which series are selected. The buttons have their names.
- The help hides what is behind it, and a `StaticPlot` is a picture.
- Every text comes from `PlotLocalizations`, so it can be
  [translated](localization.md).

Give the series a `label`, the points a `label` and the axes a `title`. That is most
of what a reader hears.

An annotation or a series of your own is drawn on the canvas, where a screen reader
can't find it. If it carries a meaning, say it in a `Semantics` widget around the
plot, or in an overlay of your own. The same holds for units, and for angles that are
written in degrees:

```dart
Semantics(
  label: 'A rose with four petals. Angles are in degrees.',
  child: Plot(
    spec: PlotSpec(series: [PolarSeries(rExpression: 'cos(2*theta)')]),
    grid: const PolarGrid(),
  ),
);
```

## Keyboard

`Tab` goes to the plot, to its draggable points, to the rows of the legend and to the
buttons, and then on to the rest of the page. A ring shows where it is. Its color is
`PlotTheme.focusColor`.

| Key | What it does |
|---|---|
| Arrow keys | Move the view |
| Arrow keys on a draggable point | Move the point, by a tenth of that with `Shift` |
| `+` and `-` | Zoom |
| `R` | Back to the start |
| `Ctrl/Cmd+Z`, `Ctrl+Y` | Undo and redo |
| `[` and `]` | Go through the points of interest |
| `Enter`, `Space` | Press a button, or select a series in the legend |
| `?` | Show the help |
| `Esc` | Close the help, let go of the selection, or leave the fullscreen page |

What a [`PlotTool`](interactivity.md#drawing-and-moving-shapes) does is up to you, so
give the reader another way to do it, for instance a list of the shapes with fields for
their points.

## Text size and contrast

Tick labels, titles, annotations and overlays follow the text size that the reader
chose on their device, and are bold where they asked for that. Text on the canvas
grows up to twice its usual size.

The colors that the series get by themselves have a contrast of at least 3 to 1 on a
light and on a dark plot, and texts have one of at least 4.5 to 1. An app with a
`highContrastTheme` gives its plots those colors too.

## Without colors

Color alone doesn't tell a red curve from a green one for everyone. The legend shows
the dashes of a line and the marker of single points, so give the series different
ones:

```dart
PlotSpec(series: [
  FunctionSeries(expression: 'sin(x)', label: 'with friction'),
  FunctionSeries(
    expression: 'cos(x)',
    label: 'without',
    dashPattern: const [8, 4],
  ),
]);
```

## Fingers

On phones and tablets the buttons are 48 pixels large on Android and 44 on iOS, and
smaller only in a plot without the room for that. The rows of the legend are up to 36
pixels high, so that a long legend leaves room for the plot; the curve itself can be
tapped as well. `ControlDockStyle.buttonSize` and `LegendStyle.rowVerticalPadding`
change that.

What a pinch does, the buttons do too, and `+` and `-`.

## Motion

For people who asked their device for less motion, the view arrives at once and
`SeriesTraceAnimation` rests. See [Animations](animation.md).
