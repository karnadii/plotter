# Series types

These are the series that come with plotter. You can also
[make your own](extension-cookbook.md).

## What all series share

- **A number that can change is a formula.** Bounds such as `xMin`, `tMax` and
  `thetaMax`, a radius, an angle and the coordinates of a `PlotPoint` are text, so
  they can use [parameters](getting-started.md#parameters). `PlotPoint.at(1, 2)` is a
  fixed point.
- **Data is numbers.** `DataSeries` and `RegressionSeries` take a `List<Offset>`.
- **Order.** Later series are drawn on top. Heatmaps and filled contours cover the
  whole plot, so they are always under the axes and every other series.
- **Turning.** Shapes and data turn counterclockwise, as in math. Texts and images
  turn clockwise, as widgets do.
- **Mistakes show at once.** A constructor throws an `ArgumentError` for a number that
  makes no sense, such as a negative radius. A formula can't be checked before it is
  calculated, so it leaves a gap where it has no value.
- **Changing one.** `copyWith` checks the new values like the constructor does.

[Common fields](#common-fields) and the [SeriesStyle reference](#seriesstyle-reference)
are at the end of this page.

## FunctionSeries — `y = f(x)`

The workhorse. Evaluated for every pixel column inside the viewport.

```dart
FunctionSeries(expression: 'sin(x)')
FunctionSeries(
  expression: 'a * exp(-b * x)',
  color: Colors.deepOrange,
  label: 'Decay',
  areaFill: PlotAreaFill(baseline: 0, fillOpacity: 0.2),
)
```

| Field | Notes |
|---|---|
| `expression` | The formula. [`FunctionSeries.family`](#list-expressions) takes several `expressions` |
| `xMin` / `xMax` | Optional per-series domain bounds (string expressions, evaluated with the parser) |
| `domainPredicate` | Optional predicate expression — sample is dropped when this returns 0 / NaN / non-finite |
| `variable` | Name that stands for the horizontal axis in the formulas (default `x`) |
| `label` | Legend label (defaults to the expression) |
| `color` | Line color override (palette index otherwise) |
| `lineWidth` | Override stroke width |
| `dashPattern` | Override dash pattern |
| `areaFill` | Shade the region between the curve and `baseline` (default 0) |
| `style` | `SeriesStyle` for finer control (markers, opacity, etc.) |
| `yAxis` | `YAxisSide.left` (default) or `YAxisSide.right` |
| `showInLegend` | `true` by default |

For values that you already have, `FunctionSeries.fromSampledValues(points)`
sorts the finite `(x, y)` samples by x, collapses duplicate x values, and
builds a piecewise-linear interpolation expression as an ordinary
`FunctionSeries`. The domain is pinned to the sampled range so the curve does
not extrapolate; a single sample becomes a constant function. All styling,
fill and domain-predicate options are accepted.

```dart
FunctionSeries.fromSampledValues(
  [Offset(0, 0), Offset(2, 4), Offset(4, 2)],
  label: 'interpolated',
)
```

## ParametricSeries — `(x(t), y(t))`

Curve traced by a parameter `t` over `[tMin, tMax]`.

```dart
ParametricSeries(
  xExpression: '16 * sin(t)^3',
  yExpression: '13 * cos(t) - 5 * cos(2*t) - 2 * cos(3*t) - cos(4*t)',
  tMin: '0',          // math expression for the start of the t range
  tMax: '2 * pi',     // math expression for the end of the t range
  color: Colors.redAccent,
  label: 'Heart curve',
)
```

Standard fields: `label`, `color`, `lineWidth`, `dashPattern`, `style`,
`yAxis`, `showInLegend`.

`variable` is the name that runs from `tMin` to `tMax` in the formulas. It is
`t` by default:

```dart
ParametricSeries(
  xExpression: 'sin(u)',
  yExpression: 'cos(u)',
  variable: 'u',
)
```

## PolarSeries — `r = f(θ)`

A curve that gives the distance from the origin for every angle.

```dart
PolarSeries(
  rExpression: '2 * cos(3 * theta)',
  thetaMin: '0',
  thetaMax: '2 * pi',
  color: Colors.deepPurple,
)
```

`thetaMin` and `thetaMax` are expressions, like `ParametricSeries.tMin` /
`tMax` and `FunctionSeries.xMin` / `xMax`, so a range can depend on a
parameter. They are evaluated with the active parameters at sample time:

```dart
PolarSeries(
  rExpression: 'theta',
  thetaMax: 'a + pi',
)
```

A literal inverted range (`thetaMin: '1', thetaMax: '0'`) is rejected at
construction. A bound that does not evaluate to a finite number, or
`thetaMax <= thetaMin` at sample time, leaves the curve empty and reports
`PlotFrameFailureCause.rangeDegenerate` on `controller.signals.diagnostic`
instead of silently substituting a default. Auto-fit uses the same resolved
range.

The formula gives `r` and can't be a relation such as `r <= 2`. For a region, use an
`ImplicitSeries` with `sqrt(x^2 + y^2)` for `r` and `atan2(y, x)` for `θ`. Fixed points
in polar coordinates go into `PolarSeries.points`.

## ImplicitSeries — `f(x, y) ? 0`

Marching-squares contour for `= 0`, shaded region for `<=` / `>=` / `<` / `>`.

```dart
ImplicitSeries(expression: 'x^2 + y^2 = 4', label: 'Circle');
ImplicitSeries(expression: 'y >= x^2', label: 'Above the parabola');
ImplicitSeries(expression: 'sin(x) + cos(y) <= 0', label: 'Region');
```

The grid resolution is pixel-derived by default (`canvas/4` per axis,
capped at 300). Pass `resolution` (cells per axis, 10–600) to
resolve world-scale features the pixel grid misses when zoomed out.

If your parser already classifies the relation, you can pass the
split form (`lhsExpression` + `rhsExpression` + `operator`) and skip
the sampler's string detection entirely. See
[Sampling → Implicit series](sampling.md#equations-and-inequalities).

## PointSeries — `(x, y)` from scalar expressions

A single point whose coordinates are computed from math expressions.
`position` is a `PlotPoint` evaluated as scalars — expressions may
depend on `PlotParameters` but not on `x` or `t`.

```dart
// Static marker at (1, 2).
PointSeries(position: const PlotPoint.at(1, 2), label: 'Origin')

// Marker driven by parameters — moves when the parameters change.
PointSeries(
  position: PlotPoint('a', 'b'),
  style: const SeriesStyle(
    pointShape: PointShape.square,
    pointRadius: 8,
  ),
)
```

Marker shape and size come from `SeriesStyle.pointShape` and
`SeriesStyle.pointRadius` (same as `DataSeries`). Defaults to a
circle whose radius is derived from `lineWidth`.

A point can carry its own label and drag metadata, bridging the expression
model to the existing `DraggablePoint` interaction layer:

```dart
final p = PointSeries(
  position: PlotPoint('a', 'b'),
  label: 'A',
  showLabel: true,
  labelAnchor: LabelAnchor.right,
  dragMode: DragMode.vertical, // lock x, drag y only
  xParam: 'a',
  yParam: 'b',
);

// Opt in to dragging by adding the descriptor the point already carries.
final draggable = p.toDraggablePoint();
Plot(
  spec: PlotSpec(series: [p]),
  // Where the point starts.
  parameters: const PlotParameters({'a': 1, 'b': 2}),
  draggablePoints: [?draggable],
)
```

`showLabel` defaults to `false` and `labelAnchor` to `above`; `dragMode` is
`null` (static) by default. `toDraggablePoint()` throws if a drag mode is set
without both parameter names, because dragging has to know which ones to change.

## DataSeries — `(x, y)` from data, optional connected line

Measured data, as points, a line or both. `showPoints`, `showLines`, `closed` and
`filled` choose what is drawn. A point with a `NaN` is a missing value: the line stops
before it and goes on after it. For a shape whose corners are formulas, use a
[`PolygonSeries`](#shapes).

```dart
const measuredPoints = [Offset(0, 1), Offset(1, 3), Offset(2, 2)];

// Pure scatter — markers only, no connecting line.
DataSeries(
  data: measuredPoints,
  style: const SeriesStyle(
    pointShape: PointShape.triangle,
    pointRadius: 6,
  ),
)

// Line graph — points connected by a stroked line, no markers.
DataSeries(
  data: measuredPoints,
  showPoints: false,
  showLines: true,
  lineWidth: 2,
)

// Scatter + connecting line.
DataSeries(
  data: measuredPoints,
  showPoints: true,
  showLines: true,
)

// Closed outline with an independent fill color.
DataSeries(
  data: measuredPoints,
  showPoints: false,
  showLines: true,
  closed: true,
  filled: true,
  color: Colors.red,
  lineWidth: 3,
  dashPattern: const [8, 4],
  style: const SeriesStyle(
    fillColor: Colors.blueGrey,
    fillOpacity: 0.3,
  ),
)
```

`data` is `List<Offset>` in data coordinates (not screen). Marker
shape comes from `SeriesStyle.pointShape` (`PointShape.circle`,
`square`, `diamond`, `triangle`, `cross`) and size from
`SeriesStyle.pointRadius`. Both default to a circle whose radius is
derived from `lineWidth`.

`closed: true` closes only the outline. `filled: true` fills the region
and also closes its path. Fill color and opacity come from
`SeriesStyle.fillColor` / `fillOpacity`; left out, it is the series color
at an opacity of 0.2. The outline continues to use `color`,
`lineWidth`, and `dashPattern`.

Apply a math-space transform without rebuilding the vertex list:

```dart
DataSeries(
  data: const [Offset(0, 0), Offset(4, 0), Offset(2, 3)],
  closed: true,
  transform: const DataSeriesTransform(
    origin: Offset(1, 1),
    scale: Offset(1.5, 0.75),
    rotation: pi / 4,
    translation: Offset(3, -2),
  ),
)
```

The fixed order is scale around `origin`, rotate counter-clockwise around the
same origin, then translate in data coordinates. Auto-fit uses the transformed
vertices.

## TextSeries — a single text label at (x, y)

Drop one text label at a math-expression position. The (x, y)
coordinates are math expressions evaluated at sample time, and
`text` is the literal string drawn at that point. The position can use parameters, so
the label can follow a slider or a dragged point.

```dart
TextSeries(
  text: 'Peak',                              // literal label text
  position: const PlotPoint('pi/2', 'a'),    // formulas for (x, y)
  fontSize: 14,
  textAlign: TextAlign.center,
)
```

For a widget in place of plain text, set `widgetOverlay: true` on the series and
pass a builder to `Plot.textSeriesBuilder` (or `StaticPlot.textSeriesBuilder`):

```dart
Plot(
  spec: PlotSpec(series: [
    TextSeries(
      text: 'f(x)',
      position: const PlotPoint('0', '1'),
      widgetOverlay: true,
    ),
  ]),
  textSeriesBuilder: (context, series) =>
      Chip(label: Text(series.resolvedText())),
)
```

See [Annotations → LaTeX TextSeries](annotations.md#latex-textseries-data-driven-labels)
for more.

## ContourSeries — lines of equal height of `z = f(x, y)`

```dart
// About ten round levels, picked for the values in view.
ContourSeries(expression: 'x^2 - y^2', filled: true, labeled: true)

// Circles of radius 1 and 2 around the origin.
ContourSeries(
  expression: 'x^2 + y^2',
  levels: [1.0, 4.0],
  label: 'level curves',
)
```

| Field | Notes |
|---|---|
| `levels` | The `z` values to draw a line at. `null` (default) picks round values that follow the view; a list keeps the lines at the same heights while the plot pans |
| `levelColors` | One color per level, in the order of `levels`. `null` draws every line in the series color |
| `filled` | Also colors the bands between the levels, with `levelColors` or else from dark to bright like a heatmap |
| `fillOpacity` | Opacity of the bands (default `0.5`) |
| `labeled`, `labelStyle` | Writes the level on each line |

The grid resolution is pixel-derived by default (`canvas/4` per axis,
capped at 300); pass `resolution` (cells per axis, 10–600) to
resolve finer detail. All levels share a single sampling of the grid.

## NumberLineSeries — a 1D inequality on the plot's x axis

Drops a number-line-style segment or ray directly onto the plot, useful
for marking solution intervals of inequalities without expanding them
into full 2D shading.

```dart
// Closed interval [−1, 1] on the x axis at y = 0.
NumberLineSeries(
  min: '-1',
  minInclusive: true,
  max: '1',
  maxInclusive: true,
  yLevel: '0',
  label: '|x| <= 1',
)

// Open ray x > 0 anchored at y = 0.5.
NumberLineSeries(
  min: '0',
  yLevel: '0.5',
  label: 'x > 0',
)
```

At least one of `min` / `max` must be supplied.
The endpoints are filled / unfilled according to `minInclusive` /
`maxInclusive` (both default to `false`, i.e. open).

## ImageSeries — raster blit in math coordinates

Draws an `ui.Image` at a `(x, y)` math-space center with math-space
`width` / `height`. Useful for embedding logos, watermarks, or any
pre-rasterized graphic that should pan and zoom with the plot.

```dart
ImageSeries(
  image: image, // a ui.Image
  center: PlotPoint.at(4.5, -2),
  width: 2.0, height: 1.0,
  opacity: 0.8,
  rotation: pi / 6,  // radians, clockwise
  label: 'logo',
)
```

| Field | Notes |
|---|---|
| `image` | The `ui.Image` to draw. `null` is a no-op (handy for "image not yet loaded" states) |
| `center` | The middle of the image, as a `PlotPoint` that can use parameters |
| `width`, `height` | Math-space extent. Image is stretched to fit if the aspect ratios differ |
| `opacity` | 0.0 – 1.0 (default 1.0) |
| `rotation` | Clockwise rotation in radians, applied around the image center |
| `interactive` | `true` lets the reader drag the image. The new place goes to `Plot.onImagePositionChanged`, and your app moves the image (default `false`) |

On a logarithmic axis, the same `width` takes fewer pixels at larger values. The whole
image has to lie at positive values there, or else it isn't drawn.

An image that is still loading can be `null` at first. Give the plot a new series once
the image is there.

## VectorFieldSeries — `F(x, y) = <dx, dy>` over a grid

```dart
VectorFieldSeries(
  dxExpression: '-y / (x^2 + y^2)',
  dyExpression: 'x / (x^2 + y^2)',
)
```

| Field | Notes |
|---|---|
| `dxExpression`, `dyExpression` | Required. Evaluated as functions of `x` and `y` |
| `resolution` | Arrows per axis (default 20). The renderer keeps their number bounded under zoom |
| `normalize` | `true` by default — every arrow is scaled to the same pixel length so direction is the only encoded signal and the field stays readable near singularities. Set to `false` for true-magnitude scaling where the largest arrow fills the cell |
| `magnitudeColors` | Optional color ramp keyed on per-sample magnitude. `null` (default) uses the assigned palette color for every arrow |
| `minMagnitude`, `maxMagnitude` | Color-domain bounds when `magnitudeColors` is non-null. `null` (default) means use the sampled frame's live min/max |
| `style.lineWidth` | Stroke width for the main arrow line (arrowhead size is derived from the cell) |

## SlopeFieldSeries — slope field + integrated trajectories

```dart
SlopeFieldSeries(
  expression: '-x / y',                  // y' = -x/y
  resolution: 18,
  initialConditions: [const Offset(1, 0.5), const Offset(-1, -0.5)],
  trajectoryColor: Colors.deepPurple,
)
```

Renders a slope field `y' = expression(x, y)` and, optionally,
RK4-integrated trajectories from each point in `initialConditions`.

| Field | Notes |
|---|---|
| `expression` | Required. The RHS of `y' = f(x, y)` |
| `resolution` | Ticks per axis (default 20) |
| `initialConditions` | `Offset(x, y)` start points for RK4 trajectories. Empty (default) renders the field only |
| `stepCount` | RK4 steps per trajectory per direction (default 200). Raise for stiff or fast-oscillating RHS |
| `trajectoryColor` | Stroke color for trajectories. `null` (default) reuses the assigned palette color |
| `trajectoryWidth` | Stroke width for trajectories. `null` falls back to `series.style.lineWidth ?? 1.0` |
| `fieldOpacity` | Multiplier on the assigned color for the slope ticks (default `0.4`). Composed with `series.style.opacity` |
| `fieldLineWidth` | Stroke width for the slope ticks (default `null` → `1.0` logical pixel) |
| `showArrowheads` | `true` by default. `false` leaves plain ticks, as a slope has no direction |

## BarChartSeries — categorical bars

```dart
BarChartSeries(
  bars: const [
    BarChartItem(position: 0, length: 3),
    BarChartItem(position: 1, length: 5),
    BarChartItem(position: 2, length: 2),
  ],
  vertical: true,
)
```

| Field | Notes |
|---|---|
| `bars` | `List<BarChartItem>`. Each item has `position` (axis value) and `length` (bar height/width) |
| `vertical` | `true` (default) for vertical bars, `false` for horizontal |
| `barWidth` | Width of each bar in axis units. `0.8` by default |

## HistogramSeries — pre-binned histogram

```dart
HistogramSeries(
  bins: const [
    HistogramItem(min: 0, max: 1, height: 3),
    HistogramItem(min: 1, max: 2, height: 7),
    HistogramItem(min: 2, max: 3, height: 4),
  ],
  vertical: true,
)
```

| Field | Notes |
|---|---|
| `bins` | `List<HistogramItem>`. Each item has `min`, `max` (bin edges) and `height` (count/frequency) |
| `vertical` | `true` (default) for vertical bars, `false` for horizontal |

## FrequencyPolygonSeries — frequency polygon

Connects bin centers with a polyline instead of drawing bars. By default
the first and last vertices drop to the baseline (`y = 0`) so the shape
reads as a distribution.

```dart
FrequencyPolygonSeries(
  points: const [
    FrequencyPolygonPoint(x: 0.5, y: 3),
    FrequencyPolygonPoint(x: 1.5, y: 7),
    FrequencyPolygonPoint(x: 2.5, y: 4),
  ],
  closeAtBaseline: true, // default
  baseline: 0.0,         // default
)
```

| Field | Notes |
|---|---|
| `points` | `List<FrequencyPolygonPoint>`. Each item has `x` (bin center) and `y` (frequency). Non-finite values are rejected at construction |
| `closeAtBaseline` | `true` (default) connects the outer vertices down to `baseline`; `false` draws only the open polyline |
| `baseline` | Y value used by the closing segments (default `0.0`); must be finite |

`FrequencyPolygonPoint.checked(x:, y:)` throws for a value that isn't finite.

## RegionBetweenSeries — shading between two curves

Fills the area between `lower(x)` and `upper(x)`. Both are formulas, as in a
`FunctionSeries`.

```dart
RegionBetweenSeries(
  upperExpression: 'sin(x) + 1',
  lowerExpression: 'sin(x) - 1',
  xMin: '0',          // optional domain clip (expression string)
  xMax: '2*pi',       // optional domain clip (expression string)
  label: 'sin band',
  style: const SeriesStyle(fillOpacity: 0.25),
)
```

| Field | Notes |
|---|---|
| `upperExpression` | Non-empty expression string for `y_upper(x)` |
| `lowerExpression` | Non-empty expression string for `y_lower(x)` |
| `xMin` / `xMax` | Optional x-domain bounds (expression strings, evaluated with the parser). `null` spans the viewport |
| `label` | Legend label (defaults to `Region <n>`) |
| `style` | `SeriesStyle` for finer control. `fillColor` overrides the fill color; `fillOpacity` (default `0.2`) sets band transparency; `dashPattern` optionally dashes both boundary outlines |
| `color` | Line / base fill color override (palette index otherwise) |
| `lineWidth` | Outline stroke width (used when a dash pattern is set) |
| `dashPattern` | When non-empty, draws both boundaries as dashed lines |
| `yAxis` | `YAxisSide.left` (default) or `YAxisSide.right` |
| `showInLegend` | `true` by default |
| `domainPredicate` | Optional predicate expression — a column is dropped when it returns 0 / NaN / non-finite |

All four formulas can use parameters. Where a bound has no value, or can't be shown on a
logarithmic axis, there is a gap. Both bounds count when the view is fitted, and the
pointer snaps to the upper one.

## BoxPlotSeries — box-and-whisker

```dart
BoxPlotSeries(
  boxes: const [
    BoxPlotItem(position: 0, min: 1, q1: 2, median: 3, q3: 4, max: 5),
    BoxPlotItem(position: 1, min: 0, q1: 1, median: 2.5, q3: 3.5, max: 4, outliers: [5.5]),
  ],
  vertical: true,
)
```

| Field | Notes |
|---|---|
| `boxes` | `List<BoxPlotItem>`. Each item has `position`, `min`, `q1`, `median`, `q3`, `max`, and optional `outliers` |
| `vertical` | `true` (default) for vertical boxes, `false` for horizontal |
| `boxWidth` | Width of each box in axis units. `0.5` by default |

`BoxPlotSeries.fromData` works out the quartiles and the outliers from raw values:

```dart
BoxPlotSeries.fromData(
  entries: [
    (position: 0, values: [1, 2, 2, 3, 4, 5, 12]),
    (position: 1, values: [2, 3, 3, 4, 6]),
  ],
)
```

## VectorSeries — discrete arrows

```dart
VectorSeries(
  vectors: [
    VectorItem.at(x: 0, y: 0, dx: 1, dy: 1),
    VectorItem(origin: const PlotPoint('a', '0'), dx: 'cos(t)', dy: 'sin(t)'),
  ],
)
```

| Field | Notes |
|---|---|
| `vectors` | `List<VectorItem>`. Each item has `origin` ([PlotPoint]) and `dx`, `dy` displacement expressions (use `VectorItem.at(x:, y:, dx:, dy:)` for fixed numbers) |
| `arrowLength` | Arrowhead length in logical pixels (defaults to `8.0`) |

## HeatmapSeries — scalar field rendered as a color grid

```dart
HeatmapSeries(
  expression: 'sin(x) * cos(y)',
)
```

`minZ` takes the first color and `maxZ` the last. Values outside that range
take the end colors, and undefined ones stay transparent.

| Field | Notes |
|---|---|
| `expression` | Required. Evaluated as a function of `x` and `y` |
| `resolution` | Cells along each axis, up to 256. Left out, a cell is about six pixels, and larger while something moves |
| `minZ`, `maxZ` | Ends of the color range. A bound that is left out follows the lowest or highest value in view; set both to keep the colors still while the plot pans or a parameter moves |
| `colors` | Ramp of any number of colors. `null` (default) is viridis, from indigo to yellow |
| `style.opacity` | Multiplier on the painted cells (default `1.0`) |

## List expressions

`FunctionSeries`, `ParametricSeries` and `PolarSeries` have a `.family` for several
curves that belong together, such as `[1, 2, 3] * x`:

```dart
// y = x, y = 2x and y = 3x
FunctionSeries.family(
  expressions: ['1 * x', '2 * x', '3 * x'],
  style: const SeriesStyle(
    listColors: [Colors.red, Colors.green, Colors.blue],
  ),
)

// Three circles
ParametricSeries.family(
  xExpressions: ['1*cos(t)', '2*cos(t)', '3*cos(t)'],
  yExpressions: ['1*sin(t)', '2*sin(t)', '3*sin(t)'],
)
```

A family is one series: it has one label in the legend, and is selected as a whole.
`SeriesStyle.listColors` gives its curves colors of their own, over and over again
when there are more curves than colors. Without it, each curve takes the next color of
the theme.

A formula itself can't hold a list. For an app whose users type one,
`ExpressionParser.expandListComprehension` writes it out:

```dart
FunctionSeries.family(
  // k*x for every k from 1 to 5
  expressions: ExpressionParser.expandListComprehension('[k*x for k=1..5]'),
)
```

## Complex plane

`ComplexPointSeries` plots complex values on the `(re, im)` plane.
`ComplexPointSeries(realExpression:, imaginaryExpression:)` draws a single value.
`ComplexPointSeries.family` takes `realExpressions` and `imaginaryExpressions`, two lists
of the same length, and draws a point for each pair. The formulas themselves calculate
with real numbers.

## Tables

`TableSeries` renders named columns against the zero-based row index.
Columns are either literal (`TableColumn.values(name, values)`) or computed
(`TableColumn.expression(name, expression)`), where the expression is
evaluated by the parser once per row with `x` bound to the row index and plot
parameters available. `showPoints` / `showLines` control the rendering, and
`SeriesStyle.listColors` colors successive columns.

Each column can override its own presentation without splitting the table:

```dart
TableSeries(
  columns: [
    TableColumn.values('observed', const [1.2, 2.1, 2.9], showLines: true),
    TableColumn.expression(
      'trend',
      'm*x + b',
      showPoints: false,
      color: const Color(0xFFEF4444),
    ),
  ],
)
```

`showPoints`, `showLines` and `color` on `TableColumn` default to `null`, which
means "inherit from the series / palette". An explicit value wins for that
column only. `TableColumn.copyWith` round-trips all fields, including clearing
an override back to `null`.

A column can also carry a regression attachment and a drag descriptor:

```dart
TableColumn.values(
  'observed',
  const [1.2, 2.1, 2.9],
  regressionModel: RegressionModel.linear,
  regressionShowResiduals: true,
  dragMode: DragMode.vertical,
  xParam: 'row',
  yParam: 'value',
)
```

A `regressionModel` draws a fit through the column, like a `RegressionSeries`;
`regressionDegree` is for polynomials. With a `dragMode`, `xParam` and `yParam`,
`toDraggablePoint()` gives a point for `Plot.draggablePoints`. Dragging changes the
parameters, and your app puts the new values into the table.

## Regression

`RegressionSeries` fits a least-squares model to explicit `(x, y)` data:
`RegressionModel.linear`, `.polynomial` (with `degree`) or `.exponential`
(fitted in log space, ignoring non-positive y). The fitted polyline is
sampled across the observed x range; `showResiduals` draws a segment and a
marker from each observation to its fitted value. Degenerate data (all x
identical, singular normal equations) falls back to a constant fit rather
than a blank plot.

```dart
RegressionSeries(
  data: const [Offset(0, 1), Offset(1, 3), Offset(2, 4)],
  model: RegressionModel.linear,
  showResiduals: true,
)
```

## Dot plots

`DotPlotSeries` renders a strip of stacked dots (the discrete sibling of a
histogram). Supply precomputed `DotPlotItem(value:, stack:)` entries, or use
`DotPlotSeries.fromValues(values, min:, max:, binCount:)` to bin raw values
into equal-width buckets and stack coincident dots. `stackSpacing` sets the
world-space gap between levels and `radius` overrides the marker size.

```dart
DotPlotSeries.fromValues(
  const [12, 15, 15, 40, 41, 87],
  min: 0,
  max: 100,
  binCount: 20,
  style: const SeriesStyle(color: Colors.teal),
)
```

## Arrowheads

`SeriesStyle.arrows` places arrowheads on stroked paths: `ArrowDirection.none`
(default), `.positive` (forward end, useful with `RaySeries` and
`VectorSeries`) and `.both`. It is the same `ArrowDirection` as
`AxisStyle.arrows`. Arrowheads follow the path's own metrics, so they also work
on polylines and curves.

## Shapes

Every shape keeps its exact form instead of a list of points, so it stays sharp
however far you zoom in, and a pointer snaps to the shape itself. (`DataSeries`
is for literal point lists.)

| Type | What says where it is | Draws |
|---|---|---|
| `SegmentSeries` | `start`, `end` | A line from end to end |
| `LineSeries` | `point1`, `point2` | A line across the whole plot |
| `RaySeries` | `origin`, `through`, or `RaySeries.fromDirection` | A line from `origin` to the edge of the plot |
| `CircleSeries` | `center`, `radius` | A circle |
| `EllipseSeries` | `center`, `radiusX`, `radiusY`, `rotation` | An ellipse |
| `ConicSeries` | `a` to `f`, or `ConicSeries.of` | An ellipse, a parabola or a hyperbola |
| `RectangleSeries` | `center`, `width`, `height`, `rotation` | A rectangle |
| `ArcSeries` | `center`, `radius`, `startAngle`, `endAngle` | An arc, or a sector when it is `filled` |
| `PolygonSeries` | `vertices`, `closed`, or `PolygonSeries.regular` | A polygon, or an open line through the points |
| `BezierSeries` | `points`, `degree` | A Bézier curve, or a chain of them |
| `AngleSeries` | `point1`, `vertex`, `point2`, `radius` | The arc between two arms, and a square for a right angle |

Points are `PlotPoint`s, every other size is an expression, and angles are in
radians, counter-clockwise. Circles, ellipses, rectangles, arcs, polygons and Bézier
curves take `filled: true`.

```dart
SegmentSeries(start: PlotPoint.at(0, 0), end: PlotPoint.at(4, 3));
RaySeries(origin: PlotPoint.zero, through: PlotPoint.at(1, 0.5));
CircleSeries(center: PlotPoint.at(2, 2), radius: '3', filled: true);
EllipseSeries(
  center: PlotPoint.at(-2, 1),
  radiusX: '3',
  radiusY: '1.5',
  rotation: 'pi/6',
);
ArcSeries(
  center: PlotPoint.zero,
  radius: '2',
  startAngle: '0',
  endAngle: 'pi/2',
  filled: true,
);
PolygonSeries.regular(center: PlotPoint.zero, radius: '2', sides: 5);
```

### Labels, angles and slopes

`showLabel: true` also writes the `label` next to the shape. An angle shows its
size with `measure`, and a line or a segment its slope as a triangle with
`showSlope`:

```dart
SegmentSeries(
  start: PlotPoint.at(0, 0),
  end: PlotPoint.at(4, 3),
  label: 'AB',
  showLabel: true,
  showSlope: true, // 4 to the right, 3 up
);
AngleSeries(
  point1: PlotPoint.at(4, 0),
  vertex: PlotPoint.zero,
  point2: PlotPoint.at(3, 3),
  radius: '1.5',
  label: 'α',
  showLabel: true,
  measure: AngleUnit.degrees, // α = 45°
);
```

### Conic sections

A `ConicSeries` draws every point where `a*x^2 + b*x*y + c*y^2 + d*x + e*y + f` is
zero. `PlotConic` builds one from its foci or from five points:

```dart
ConicSeries(a: '1', c: 'k', f: '-4'); // from ellipse to hyperbola with k
ConicSeries.of(
  PlotConic.parabola(
    focus: const Offset(0, 1),
    directrix: (const Offset(0, -1), const Offset(1, -1)),
  ),
);
```

### Bézier curves

A `BezierSeries` starts at its first point and ends at its last one, and the points
in between pull it towards them. The usual cubic curve has two of those. A chain goes
on where the piece before ends, so two pieces take seven points and three take ten:

```dart
const points = [
  PlotPoint.at(-3, 0), // the start
  PlotPoint.at(-2, 3),
  PlotPoint.at(-1, 3),
  PlotPoint.at(0, 0), // the end of the first piece, the start of the second
  PlotPoint.at(1, -3),
  PlotPoint('a', 'b'),
  PlotPoint.at(3, 0), // the end
];

BezierSeries(points: points);
// The points that pull, joined by a thin line.
PolygonSeries(vertices: points, closed: false, dashPattern: const [4, 4]);
```

The curve has no corner where two pieces meet if the points before and after that
place are on one line through it, as above. `degree: 2` has a single point in between,
and a higher degree has more.

`PlotGeometry.smoothCurve` finds the points for a line that was drawn by hand. It
leaves out the wobbles and keeps the corners. The *Drawing Tools* page of the
[example](../example) does this when the finger lets go:

```dart
/// [drawn] holds the `PlotPointer.canvas` positions of one drag.
BezierSeries smooth(List<Offset> drawn, PlotController controller) {
  // The curve misses the line by no more than 4 pixels.
  final points = PlotGeometry.smoothCurve(drawn, tolerance: 4);
  return BezierSeries(
    points: [
      for (final p in points) PlotPoint.fromOffset(controller.canvasToWorld(p)),
    ],
  );
}
```

`drawn` has at least two different points here. After a tap the list of points is
empty, and there is no curve.

### Constructions

`PlotGeometry` works on plain `Offset`s with a ruler and a compass: midpoints,
perpendiculars, bisectors, circles through three points, tangents, intersections,
mirror images, rotations, distances, areas and angles. A line is a pair of points,
so one construction feeds the next and then a series:

```dart
const a = Offset(0, 0);
const b = Offset(4, 0);
const c = Offset(1, 3);

final circle = PlotGeometry.circumcircle(a, b, c)!;
final height = PlotGeometry.perpendicularLine((a, b), c);

CircleSeries(
  center: PlotPoint.fromOffset(circle.center),
  radius: '${circle.radius}',
);
LineSeries(
  point1: PlotPoint.fromOffset(height.$1),
  point2: PlotPoint.fromOffset(height.$2),
);
```

Plotter doesn't remember how a point was constructed. When `a` moves, compute the
rest again, or write it as expressions:

### Shapes that follow parameters

Positions are `PlotPoint`s and radii and angles are expression strings, so a figure
can be *defined from* parameters instead of being rebuilt by the host. `const
PlotPoint.at(1, 2)` is a fixed point; `PlotPoint('a', 'b + 1')` is a point whose
coordinates are expressions evaluated with the live parameters (the same language
as every other series, `'pi/2'` and `'sqrt(r)'` included):

```dart
// A triangle, a circle centred on A through B, all from three draggable points.
PolygonSeries(vertices: [PlotPoint('a', 'b'), PlotPoint('c', 'd'), PlotPoint('e', 'f')]);
CircleSeries(center: PlotPoint('a', 'b'), radius: 'sqrt((c-a)^2 + (d-b)^2)');
```

Drag a `DraggablePoint` (`xParam: 'a', yParam: 'b'`), feed the values back through
`Plot(parameters:)`, and every figure moves together. See the *Dependent Geometry*
example.

- **Fixed values are checked at construction** (`ArgumentError`, in release builds
  too): a non-finite coordinate, a non-positive radius, a line through one point.
  An expression cannot be checked until it is evaluated.
- **An undefined figure draws nothing.** If an expression evaluates to a
  non-number, or to a degenerate shape (negative radius, a line through one point, an
  angle arm on its vertex), the series stays in the frame (so palette slots do not
  shift and a hidden/shown toggle is stable) but paints, snaps and fits to nothing.
  `SampledSeries.isDefined` reports it.
- Auto-fit evaluates the expressions with the current parameters.

Lines and rays never widen a fitted view beyond the point where they come closest
to its center. On a logarithmic axis straight lines and circles bend, and are
followed as closely as anywhere else. `SeriesStyle.dashPattern`, `opacity`,
`fillColor`, `fillOpacity` and `arrows` work on every shape.

## Restricted domain per series

`domainPredicate` says where a series exists. It is a condition that is checked at
every point:

```dart
FunctionSeries(
  expression: 'sin(x)',
  domainPredicate: '0 < x < a', // `a` is a parameter
)
```

- It uses the variable of the curve: `x`, or `t` for a `ParametricSeries` and `theta`
  for a `PolarSeries`. For points, data and texts, `x` is their place on the x axis.
- It can hold `<`, `<=`, `>`, `>=`, `==` and `!=`, also in a chain. Any formula works:
  a point stays when the value is a number other than 0.
- The line stops at the edge and doesn't bridge the hole.
- Fitting the view leaves out what is cut off.
- Grids, fields, bars, boxes and images ignore it.

A condition inside a formula is an alternative: see [Formulas](formulas.md).

## Trace animation

A curve that draws itself over time. `SeriesTraceAnimation` does it for a
`ParametricSeries`:

```dart
SeriesTraceAnimation(
  series: ParametricSeries(
    xExpression: 'cos(3 * t)',
    yExpression: 'sin(2 * t)',
  ),
  tStart: 0,
  tEnd: 6 * pi,
  duration: const Duration(seconds: 4),
)
```

For another curve, or with your own timing, draw the series twice: once whole and
pale, and once with a `tMax` that you change in every frame. [Animation](animation.md)
shows how to do that smoothly.

## SeriesStyle reference

Every series accepts a `style: SeriesStyle(...)` for finer control.
All fields are nullable — `null` means "inherit from `PlotTheme` or
the per-series quick knobs (`color`, `lineWidth`, etc.)".

| Field | Type | Notes |
|---|---|---|
| `color` | `Color?` | Per-series color; wins over the palette |
| `lineWidth` | `double?` | Stroke width |
| `dashPattern` | `List<double>?` | `[draw, skip, ...]`; `null` = solid |
| `pointShape` | `PointShape?` | `circle` (default), `square`, `diamond`, `triangle`, `cross`. Used by `DataSeries` markers and `PointSeries` |
| `pointRadius` | `double?` | Marker radius in logical pixels; defaults to `lineWidth * 2` |
| `opacity` | `double?` | Overall series opacity, 0.0 – 1.0 |
| `fillColor` | `Color?` | Fill for filled shapes (areas, discs, polygons, bars) |
| `fillOpacity` | `double?` | Opacity of that fill |
| `arrows` | `ArrowDirection` | Arrowheads on strokes; default `none` |
| `showPois` | `bool?` | Dots at roots / extrema / intercepts. Three states: `null` (default) follows `PlotInteraction.poiVisibility`, `true` shows them where that allows, `false` never shows them. Only paints when `PlotInteraction.enableSnapToCurve` is `true` — snap math always uses these points regardless |
| `showIntersections` | `bool` | Dots at x-coordinates where this curve crosses another visible curve sharing the same y-axis. Defaults `false` |
| `listColors` | `List<Color>?` | Palette for list-expression series. The N-th sub-curve gets `listColors[N % length]` |

### How a series' look is resolved

- `color`, `lineWidth` and `dashPattern` of a series are short for the same fields in
  its `style`, and win over them. In `copyWith`, null means that you change nothing. To
  clear a color, replace the style:
  `copyWith(style: s.style?.copyWith(clearColor: true))`.
- Without a color, a series takes the color of the theme at its place in the list. Give
  it a color of its own when it should keep it in another order.
- The others fade while one series is selected.
- `opacity` multiplies with the opacity that a series has itself, such as
  `ImageSeries.opacity`, `SlopeFieldSeries.fieldOpacity` and
  `ContourSeries.fillOpacity`.

## Common fields

All series share:

| Field | Type | Notes |
|---|---|---|
| `label` | `String?` | Name in the legend; otherwise its formula, or its kind and number |
| `style` | `SeriesStyle?` | Per-series visual style |
| `color` | `Color?` | Quick color override; merged into `style` |
| `lineWidth` | `double?` | Quick stroke width override; also drives default marker radius |
| `dashPattern` | `List<double>?` | Quick dash pattern override |
| `yAxis` | `YAxisSide` | Which Y axis this series binds to |
| `showInLegend` | `bool` | Default `true` |
| `id` | `Object?` | Optional stable identity; see below |
| `visible` | `bool` | Default `true`; `false` hides the series without removing it |

### Hiding a series

With `visible: false`, a series isn't drawn, can't be selected, isn't in the legend and
doesn't count when the view is fitted. It keeps its place, so the others keep their
colors. Take it out of the list if its color should go to the next.

In a `PlotFrame`, a hidden series is a `SampledHiddenSeries`.

### Identity

Give a series an `id` when it can change while it is selected:

```dart
FunctionSeries(id: 'f', expression: 'a * x^2')
```

The selection then follows the `id`. Without one, it follows a series that is equal, so
a series whose formula changes is no longer selected. Two series with the same `id` in
one plot are a mistake, which a debug build tells you.

## Custom series types

Extend `PlotSeries`, and give the plot a renderer for it:

```dart
class MySeries extends PlotSeries {
  MySeries() : super(label: 'mine');
  @override
  List<Object?> get props => baseProps;
}

class MyRenderer extends SeriesRenderer {
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    canvas.drawCircle(
      Offset(ctx.mapX(1), ctx.mapY(2)),
      5,
      Paint()..color = color,
    );
  }
}

Plot(
  spec: PlotSpec(series: [MySeries()]),
  renderers: PlotRenderers(series: {MySeries: MyRenderer()}),
)
```

This also replaces the built-in renderer of a series, on that plot only.

To let the plot snap to your series, fit it and show its points of interest, override
`snapTo` and `sample` too: see the
[extension cookbook](extension-cookbook.md#taking-part-in-auto-fit-and-pois).

## Next

- [Styling, axes, themes →](styling.md) — palettes, axes, grid
- [Sampling →](sampling.md) — custom samplers, diagnostics, cache keys
