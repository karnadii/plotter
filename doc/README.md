# Plotter docs

Every sample in these guides starts with `import 'package:plotter/plotter.dart';`.

## Start here

| Guide | What is in it |
|---|---|
| [Getting started](getting-started.md) | Install, a first plot, formulas, parameters, what is shown, animations |
| [Series types](series.md) | Every series, with a sample: functions, equations, shapes, data, statistics, fields |
| [Styling, axes and themes](styling.md) | Themes, axes, log and date axes, a second Y axis, the kinds of grid |

## Make it interactive

| Guide | What is in it |
|---|---|
| [Interactivity](interactivity.md) | Gestures, keys, undo, dragging, snapping, drawing shapes, points of interest |
| [Controller](controller.md) | Moving the view, reading what is selected, coordinates and hit tests |
| [Overlays](overlays.md) | Buttons and widgets of your own on top of the plot |
| [Annotations](annotations.md) | Lines, points, texts and LaTeX on the canvas |
| [Animation](animation.md) | Moving parameters, curves and views, and keeping them smooth |

## Go further

| Guide | What is in it |
|---|---|
| [Formulas](formulas.md) | What a formula can hold, functions of your own, checking input, another parser |
| [Sampling](sampling.md) | A math engine of your own, and why a series is missing |
| [Extension cookbook](extension-cookbook.md) | Series, annotations, grids, axes and labels of your own |
| [Export](export.md) | A PNG of a plot, with its legend and in colors for paper |
| [Localization](localization.md) | Other languages |
| [Accessibility](accessibility.md) | Screen readers, keyboard and text size |

## About the package

| Guide | What is in it |
|---|---|
| [Glossary](glossary.md) | The words that the docs and the API use |
| [How it is built](architecture.md) | For contributors: the layers, what is public, the checks |

## At a glance

```dart sketch
Plot(
  spec: PlotSpec(series: [...]),        // what to draw, with an optional title
  viewport: ViewportSpec(...),          // the part of the plane; left out, it fits
  interaction: PlotInteraction(...),    // moving, zooming, snapping, keys
  grid: CartesianGrid(...),             // or PolarGrid, DotGrid, IsometricGrid, NoGrid
  xAxis: AxisStyle(...),                // title, numbers, arrows
  yAxis: AxisStyle(...),
  rightYAxis: SecondaryAxisSpec(...),   // a second Y axis
  scale: ScaleSpec(...),                // linear, log or dates
  annotations: [...],                   // marks that aren't data
  parameters: PlotParameters({...}),    // numbers for the formulas
  draggablePoints: [DraggablePoint(...)],
  theme: PlotTheme.dark(),
  controller: PlotController(),         // to move the view and read what is selected
  tool: MyTool(),                       // takes taps and drags to draw something
  overlays: [MyOverlay()],              // widgets on top
  dockItems: [PlotDockButton(...)],     // buttons in the dock
  renderers: PlotRenderers(...),        // how to draw something of your own
)
```

`StaticPlot` takes the same settings, except for what is interactive. It is lighter,
for lists and thumbnails.
