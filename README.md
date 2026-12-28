# Plotter

[![pub package](https://img.shields.io/pub/v/plotter.svg?include_prereleases)](https://pub.dev/packages/plotter)
[![CI](https://github.com/karnadii/plotter/actions/workflows/ci.yml/badge.svg)](https://github.com/karnadii/plotter/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/karnadii/plotter/blob/main/LICENSE)

Interactive graphs for Flutter. Give it a formula, an equation, a shape or data, and
people can move around in it, zoom, read values and drag points, as in a graphing
calculator.

**[Try the demo in your browser](https://karnadii.github.io/plotter/)**

| | |
|---|---|
| ![Two curves with the area between them](screenshots/functions.png) | ![A triangle with its circumcircle and an angle](screenshots/shapes.png) |
| ![Polar curves on a dark polar grid](screenshots/polar.png) | ![A heatmap with a circle from an equation](screenshots/fields.png) |

```dart
import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

class Graph extends StatelessWidget {
  const Graph({super.key});

  @override
  Widget build(BuildContext context) => Plot(
    spec: PlotSpec(
      series: [
        FunctionSeries(expression: 'sin(x)'),
        FunctionSeries(expression: 'cos(x)', color: Colors.red),
      ],
    ),
  );
}
```

That is the whole widget. It reads formulas itself and depends on `equatable` alone.

## Install

```yaml
dependencies:
  plotter: ^1.0.0-rc.2
```

Requires Flutter 3.47+ (Dart 3.13+).

## What you can draw

| | |
|---|---|
| **Curves** | `FunctionSeries`, `ParametricSeries`, `PolarSeries`, `ImplicitSeries` (equations and inequalities), `ContourSeries`, `RegionBetweenSeries`, `SlopeFieldSeries` |
| **Shapes** | `SegmentSeries`, `LineSeries`, `RaySeries`, `CircleSeries`, `EllipseSeries`, `RectangleSeries`, `ArcSeries`, `PolygonSeries`, `BezierSeries`, `AngleSeries`, `ConicSeries`; `PlotGeometry` for midpoints, tangents, reflections and more |
| **Data** | `PointSeries`, `DataSeries`, `TableSeries`, `BarChartSeries`, `HistogramSeries`, `BoxPlotSeries`, `DotPlotSeries`, `FrequencyPolygonSeries`, `RegressionSeries`, `ComplexPointSeries` |
| **Fields & images** | `VectorFieldSeries`, `VectorSeries`, `HeatmapSeries`, `ImageSeries`, `NumberLineSeries`, `TextSeries` |
| **Annotations** | Points, lines, texts, and LaTeX with a renderer that you choose |

A point can be a formula too, so a shape follows a slider or a dragged point:

```dart
CircleSeries(center: PlotPoint('a', 'b'), radius: 'r')
```

## Interactivity

Move and zoom with a finger, a mouse or the keyboard, undo it, read values along a
curve, tap a root or a crossing for its coordinates, and drag points. Use a
[`PlotController`](doc/controller.md) to drive the plot from your app.

Keep the controller in your widget’s state. Pass it to `Plot` in `build` and call
`controller.dispose()` when the state is disposed. The plot must be on screen
before you zoom or [export a PNG](doc/export.md).

```dart
class GraphWithZoom extends StatefulWidget {
  const GraphWithZoom({super.key});

  @override
  State<GraphWithZoom> createState() => _GraphWithZoomState();
}

class _GraphWithZoomState extends State<GraphWithZoom> {
  final controller = PlotController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Plot(
          spec: PlotSpec(series: [FunctionSeries(expression: 'x^2')]),
          controller: controller,
        ),
      ),
      FilledButton(
        onPressed: () => controller.zoomToRegion(
          xMin: -1, xMax: 1, yMin: 0, yMax: 1,
        ),
        child: const Text('Zoom to vertex'),
      ),
    ],
  );
}
```

## Styling and theming

```dart
Plot(
  spec: spec,
  theme: PlotTheme.dark(),   // or derive one from your ColorScheme
  grid: const PolarGrid(),
  xAxis: const AxisStyle(title: 'x'),
  yAxis: const AxisStyle(title: 'y'),
  rightYAxis: const SecondaryAxisSpec(
    yMin: 0,
    yMax: 100,
    style: AxisStyle(title: 'mV'),
  ),
  scale: ScaleSpec.logX,
)
```

A `SeriesStyle` sets the look of one series. The grid can also be polar, dots or
triangles, and every text can be translated. [Styling](doc/styling.md) has the rest.

## Add your own

A series, a grid, the axes or the labels of your own belong to one plot:

```dart
Plot(
  spec: PlotSpec(series: [MySeries()]),
  renderers: const PlotRenderers.empty()
      .withSeries<MySeries>(MyRenderer())
      .withChrome(ChromeLayer.grid, const MyGrid()),
)
```

A series of your own can take part in snapping, automatic zoom and points of interest.
A math engine of your own goes in as an `ExpressionParser` or a `PlotSampler`. The
[extension cookbook](doc/extension-cookbook.md) has an example of each.

## Docs

- **Start:** [Getting started](doc/getting-started.md) · [Series types](doc/series.md) · [Styling](doc/styling.md)
- **Interactive:** [Interactivity](doc/interactivity.md) · [Controller](doc/controller.md) · [Overlays](doc/overlays.md) · [Annotations](doc/annotations.md) · [Animation](doc/animation.md)
- **Further:** [Formulas](doc/formulas.md) · [Sampling](doc/sampling.md) · [Extension cookbook](doc/extension-cookbook.md) · [Export](doc/export.md) · [Localization](doc/localization.md) · [Accessibility](doc/accessibility.md)
- **The package:** [Changelog](CHANGELOG.md) · [Roadmap](ROADMAP.md)

## Example app

![Plotter gallery with the playground and category filters](screenshots/gallery.png)

```bash
cd example
flutter pub get
flutter run -d chrome
```

Try the [interactive playground and gallery](example/README.md). Edit equations,
draw shapes and export graphs, or search the 36 examples by topic.

## Contributing

Bug reports and changes are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT — see [LICENSE](LICENSE).
