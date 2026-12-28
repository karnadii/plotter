# Plotter Gallery

Use Flutter 3.47.1 to run the [Plotter](../README.md) examples locally.

```bash
cd example
flutter pub get
flutter run -d chrome
```

Open **Interactive Playground** to change a formula, adjust the axes and export
a PNG. On a phone, use the equation and settings buttons in the toolbar, then
choose **View graph** to return to the plot.

Search by title or description, or choose a category to narrow the results.

| Category | Examples |
|---|---|
| Curves | Functions, parametric and polar curves, inequalities, number lines and calculus |
| Geometry | Draggable shapes, drawing tools, Bézier curves and polar coordinates |
| Data | Scatter plots, bar charts, histograms, box plots, tables and regression |
| Fields | Heatmaps, contour lines, vectors, direction fields and differential equations |
| Motion | Animated parameters, geometric constructions and stress tests |
| Styling | Annotations, axes, images and PNG export |
| Extensions | Custom series, parsers, samplers, annotations, grids and overlays |

## Web build

From the example directory, run `flutter build web --release --wasm --base-href /plotter/`
for a project site hosted under `/plotter/`.

CI checks the package and builds the gallery. Deploying to GitHub Pages requires a
manual **CI** run from `main` with **Publish the demo** selected. Only `build/web` goes to Pages.
