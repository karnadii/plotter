# Styling, axes, and themes

## PlotTheme

`PlotTheme` is the visual configuration for the whole plot. Two
predefined constructors cover most needs:

```dart
Plot(spec: spec, theme: PlotTheme.light());
Plot(spec: spec, theme: PlotTheme.dark());
```

Without a `theme:`, a plot takes its colors from the app's `ThemeData`, as
`PlotTheme.fromThemeData(theme)` does. Call that yourself to change a part of it, or
use `PlotTheme.resolve` to pick a light or a dark theme of your own (see below). For
paper there is `PlotTheme.print()`: black on white, with darker series that can be
told apart in gray; see [Export](export.md#for-paper).

A theme has a set of sub-style objects you can override:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  grid: const CartesianGrid(color: Color(0x33888888)),
  theme: PlotTheme.dark().copyWith(
    backgroundColor: const Color(0xFF101820),
    legend: const LegendStyle(
      backgroundColor: Color(0xFF18222B),
    ),
  ),
)
```

The sub-styles are: `legend`, `coordinateReadout`, `crosshair`, `selection`,
`controlDock`, `helpOverlay`, `pinchZoomOverlay`. Each exposes a
`copyWith`; compose them like normal Dart value types.

### Font and text size

A plot always has the app's font, unless `PlotTheme.textStyle` names another for every text on the plot,
from the tick labels to the help:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  theme: PlotTheme.light().copyWith(
    textStyle: const TextStyle(fontFamily: 'Inter'),
  ),
)
```

Texts on the canvas follow the text size that the reader chose on their device, up
to twice the usual size. A renderer of your own gets the same with
`ctx.config.textStyle(color: ..., fontSize: ...)`.

### Your own light and dark theme

`PlotTheme.resolve` picks one of two themes by the brightness of the device:

```dart
Plot(
  spec: spec,
  theme: PlotTheme.resolve(
    light: PlotTheme.light(),
    dark: PlotTheme.dark(),
    brightness: MediaQuery.platformBrightnessOf(context),
  ),
)
```

The plot changes with the device, because `MediaQuery` builds the widget again. For
the brightness that the app itself chose, pass `Theme.of(context).brightness`.

### Palette

Series pick colors from `PlotTheme.seriesColors` (in order). Override:

```dart
Plot(
  spec: spec,
  theme: PlotTheme.light().copyWith(
    seriesColors: const [
      Color(0xFF1976D2),
      Color(0xFFD32F2F),
      Color(0xFF388E3C),
    ],
  ),
)
```

If the series count exceeds the palette, the colors cycle back to the
start of the list.

### Single-color mode

There's no per-plot "first color" knob — pass a single-element list
via `seriesColors` if you want every series to share one color:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  theme: PlotTheme.light().copyWith(
    seriesColors: const [Colors.deepOrange],
  ),
)
```

Per-series `color` always wins over the palette.

## Coordinate readout and legend

The legend and the coordinate readout (the cursor readout in the bottom
corner) are two separate sub-styles. Most callers only override
`legend`; reach for `coordinateReadout` if you want to move, hide, or restyle
the cursor readout independently.

```dart
Plot(
  spec: spec,
  theme: PlotTheme.dark().copyWith(
    legend: const LegendStyle(
      backgroundColor: Color(0xFF18222B),
      showLegend: true,
    ),
    coordinateReadout: const CoordinateReadoutStyle(
      position: PlotOverlayPosition.anchored(
        alignment: Alignment.bottomRight,
        margin: EdgeInsets.all(12),
      ),
    ),
  ),
)
```

Each has a background, border, padding and position of its own. To leave one out, use
`LegendStyle.hidden` or `CoordinateReadoutStyle.hidden`.

## Axes

`AxisStyle` controls each axis independently:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  xAxis: AxisStyle(
    title: 'Time (s)',
    showTickLabels: true,
    showSpine: true,
    arrows: ArrowDirection.positive,
  ),
  yAxis: AxisStyle(
    title: 'Amplitude',
    showTickLabels: true,
  ),
)
```

| Field | Default | Notes |
|---|---|---|
| `title` | `null` | Text title drawn alongside the axis |
| `showSpine` | `true` | Hide to drop the axis line (grid still draws) |
| `showTickLabels` | `true` | Hide to suppress tick numbers |
| `showMinorTicks` | `false` | Opt in for smaller, unlabeled ticks at the minor subdivision positions (ruler style — set `CartesianGrid(minorSubdivisions: 2)` for a half-step layout) |
| `arrows` | `ArrowDirection.none` | `positive` or `both` |
| `step` | `null` | A fixed distance between the labelled ticks, in place of one that follows the zoom |
| `usePiLabels` | `false` | Writes ticks as multiples of π |
| `color`, `titleStyle`, `tickLabelStyle` | from the theme | The look of this axis alone |
| `lineStyle` | `PlotLineStyle.solid` | Stroke pattern for the spine — pairs with `CartesianGrid.lineStyle` / `PolarGrid.lineStyle` / `IsometricGrid.lineStyle` |
| `spineExtent` | `AxisSpineExtent.full` | `full` spans the data rect; `positive` clips the spine to the half on the positive side of the other axis |
| `arrowHead` | `ArrowHeadStyle.triangle` | `triangle` (filled wedge) or `chevron` (open ">") |

### Title of the plot

`PlotSpec(title: 'Speed over time')` puts a title above the data, in room of its
own. `PlotTheme.titleStyle` is its style.

### Room for tick labels

Tick labels sit next to their axis, inside the plot area when the axis runs
along its edge. Give the theme some padding to move them out of the way of the
data, as on a printed chart:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: '20 * x')]),
  viewport: const ViewportSpec(xMin: 0, xMax: 10, yMin: 0, yMax: 200),
  theme: PlotTheme.light().copyWith(
    padding: const EdgeInsets.fromLTRB(48, 16, 16, 32),
  ),
)
```

Labels never overlap: a dense axis labels every second, fifth or tenth line
instead, and all labels of one axis use the same notation.

### PlotLineStyle

Controls the stroke pattern for axis spines and grid lines:

| Value | Pattern |
|---|---|
| `PlotLineStyle.solid` | Continuous line (default) |
| `PlotLineStyle.dashed` | `[4, 4]` |
| `PlotLineStyle.dotted` | `[1, 2]` |
| `PlotLineStyle.longDash` | `[8, 4]` |
| `PlotLineStyle.dashDot` | `[6, 2, 1, 2]` |

### ArrowHeadStyle

Shape of the arrowhead drawn at axis endpoints:

| Value | Description |
|---|---|
| `ArrowHeadStyle.triangle` | Filled triangle (default) |
| `ArrowHeadStyle.chevron` | Open chevron — two strokes forming ">" / "<" |

### AxisSpineExtent

How much of the axis spine to draw:

| Value | Description |
|---|---|
| `AxisSpineExtent.full` | Spans both sides of the other axis (default) |
| `AxisSpineExtent.positive` | Clips to the positive side of the other axis |

Each spine follows its origin coordinate while visible; when the
viewport pans/zooms the origin off-screen, the spine pins to the
nearest data-rect edge instead of vanishing — ticks, tick labels,
and the axis title anchor at the same position, so line and numbers
always travel together (this also covers log scales, where 0 is
never in view).

### AngleUnit

How angles are written in labels. Formulas always calculate in radians:

| Value | Description |
|---|---|
| `AngleUnit.radians` | Default. Tick labels use π notation when `AxisStyle.usePiLabels` is set, and the linear grid spacing automatically snaps to clean π multiples (`π/12`, `π/6`, `π/4`, `π/2`, `π`, …) unless an explicit `AxisStyle.step` is provided. Non-finite values or overly large spacings omit the label rather than throwing |
| `AngleUnit.degrees` | Tick labels are plain numbers |
| `AngleUnit.degreesMinutesSeconds` | Degrees, minutes and seconds, e.g. `30°15′12.5″`; exact degrees render as `30°` |

Set it with `ScaleSpec(angleUnit: ...)`; polar angle labels follow the same unit.

### Log axes

`ScaleSpec(xScale: ScaleType.logarithmic)` (and the Y equivalent) labels
the decades. When less than two decades are
in view, the values 2 to 9 between them get labels as well.

A log axis has no place for zero or negative numbers. A viewport that starts at
or below zero shows three decades below its upper bound instead, and polar and
isometric grids turn into a cartesian grid, because their circles and angles
need equal units on both axes.

### Date-time axes

Set `ScaleSpec(xAxisType: AxisType.dateTime)` (or `yAxisType`) when world values
are milliseconds since the Unix epoch. Ticks follow the local calendar: whole
hours, midnights, Mondays, the first of the month and the first of January.
`lockAspectRatio` has no effect when only one axis is a date axis. Values
that a `DateTime` can't hold get no label. See the **Log & DateTime** example page.

## Grid

`PlotGrid`:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  grid: const CartesianGrid(
    color: Color(0x22000000),
    showMinor: false,
  ),
)
```

| Grid | Description |
|---|---|
| `CartesianGrid()` | Standard rectangular grid (default) |
| `PolarGrid()` | Concentric circles + radial lines, for `PolarSeries` |
| `DotGrid()` | Filled dots at every cartesian intersection (graph-paper look) |
| `IsometricGrid()` | Three sets of parallel lines at `angle`, `angle + π/3`, `angle + 2π/3` (default `angle: π/6` -> upright 30°, 90°, 150° equilateral triangles; pass `0` for 0°, 60°, 120°) |
| `PlotGrid.none` | No grid |

Grid colors adapt to the background, so that the lines stay readable on dark and on
light plots. The `color` and `minorColor` of a grid choose your own. A picture made with
[`PlotToImage`](export.md#without-a-widget) can have exactly those colors, with
`adaptGridToBackground: false` in its `ResolvedConfig`.

## Multi-axis

Plot two series on different Y-axes:

```dart
Plot(
  spec: PlotSpec(series: [
    FunctionSeries(expression: 'x^2', yAxis: YAxisSide.left),
    FunctionSeries(expression: 'exp(x)', yAxis: YAxisSide.right),
  ]),
  rightYAxis: SecondaryAxisSpec(
    yMin: 0,
    yMax: 100,
    style: const AxisStyle(title: 'Exponential scale'),
  ),
)
```

Series with `yAxis: YAxisSide.right` are scaled against `rightYAxis`
bounds. Both Y axes are drawn.

## Log scale

```dart
Plot(
  spec: PlotSpec(series: [
    FunctionSeries(expression: 'log(x)'),
  ]),
  scale: const ScaleSpec(
    xScale: ScaleType.linear,
    yScale: ScaleType.logarithmic,
  ),
)
```

Negative or zero values are rejected — log of zero or negative is
undefined. Samples outside the representable domain become segment
breaks (curves), gaps (fields, heatmaps, discrete points) — never
streaks along the plot edge. Function curves are sampled geometrically
so every decade gets equal density. A fitted log axis shows whole decades of
the positive values, with even room on both sides. A debug build prints a warning when the bounds of a
log axis aren't positive.

## Positioning overlays

Overlay positioning lives in [Overlays → Positioning overlays](overlays.md#positioning-overlays):
every overlay sub-style exposes a `position: PlotOverlayPosition`
(`anchored` corner + margin, or `following` a live canvas point).

## Per-series style

`PlotTheme` is global — every series sees the same defaults. For
per-series overrides (color, line width, marker shape, opacity,
interest-point dots), pass `style: SeriesStyle(...)` on the series.
See [Series types → SeriesStyle reference](series.md#seriesstyle-reference)
for the full field list. A `dashPattern` without a usable length, or one that is too
fine to see, draws a solid line.

The single-series quick knobs (`color:`, `lineWidth:`,
`dashPattern:` on the constructor) and the equivalent fields inside
`style:` produce identical rendering — use whichever reads cleaner.

## Custom palettes and themes

The full theme hierarchy looks like:

```
PlotTheme
├── backgroundColor, axisColor, annotationColor, focusColor
├── seriesColors, lineWidth
├── textStyle, tickLabelStyle, titleStyle
├── padding, skipOverlappingAnnotationLabels
├── legend: LegendStyle
├── coordinateReadout: CoordinateReadoutStyle
├── crosshair: CrosshairStyle
├── selection: PlotSelectionStyle
├── controlDock: ControlDockStyle
├── helpOverlay: HelpOverlayStyle
└── pinchZoomOverlay: PinchZoomOverlayStyle
```

Each sub-style has a `copyWith`. Compose them like normal Dart
value types.

## Grid lines and numbers

`PlotChromeConfig` says how far apart the grid lines and the axis numbers are, and how
strongly they show:

```dart
Plot(
  spec: spec,
  chromeConfig: const PlotChromeConfig(
    targetPixelGap: 120, // fewer lines than the usual 80
    stepResolver: LadderNiceStepResolver.pi, // steps of π in place of 1, 2, 5
  ),
)
```

- `targetPixelGap` is the distance to aim for between two big lines, and
  `smallCanvasGap` the same on a plot whose short side is under
  `smallCanvasThreshold`.
- `stepResolver` picks the steps: `LadderNiceStepResolver.decimal`, `.pi`,
  `.piOverThree`, or one with a `StepLadder` of your own. For anything else, extend
  `NiceStepResolver`.
- `opacity` is an `OpacityLayers`: how strongly the axes and the big, small and
  smallest grid lines show.

To draw the grid, the axes or the labels yourself, see the
[extension cookbook](extension-cookbook.md).

### Angles on a polar grid

A `PolarGrid` writes an angle every 30°, and more of them where there is room:

```dart
Plot(spec: spec, grid: const PolarGrid(angleLabelStep: 45));
```

`showAngleLabels: false` leaves them out, and `showRadiusLabels: false` the numbers on
the rings. With `stickyAngleLabels: true`, an angle whose place is out of view stays at
the edge of the plot. `ScaleSpec(angleUnit: ...)` writes them in degrees.

## Next

- [Series types →](series.md)
- [Overlays →](overlays.md) — dock items, custom overlays, positioning
