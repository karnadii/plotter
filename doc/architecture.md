# How the package is built

This guide is for contributors. The guides for using the package are listed in
[doc/README.md](README.md).

## Layers

The folders of `lib/src/` form eight layers. A file imports only from its own layer
or a lower one, and no two folders import each other in a circle.

| Layer | Folder | What is in it |
|---|---|---|
| 8 | `widgets/` | `Plot`, `StaticPlot`, the animation widgets, and in `overlays/` the legend, buttons, readout and cards |
| 7 | `state/` | `PlotController`, gestures, the keyboard, undo, linked plots, `PlotTool` and the PNG export |
| 6 | `sampling/` | `PlotSampler` and what turns series into points: `curves/`, `batch/` (whole lists of values at once), `kernels/` and `auto_fit/` |
| 5 | `rendering/` | What draws: `axes/`, `grid/`, `annotations/` and `series_renderers/`, put together by `painters/`. `drawing/` holds what they share, and `interfaces/` what you implement for a renderer of your own |
| 4 | `frame/` | `PlotFrame`, the sampled series, points of interest and crossings |
| 3 | `parsing/`, `l10n/` | `ExpressionParser`, the default `MathParser` with its grammar in `math/`, and every text |
| 2 | `config/`, `style/`, `series/`, `annotation/` | What you describe a plot with: values without behaviour |
| 1 | `core/` | Enums, checks, number formats, `PlotMath` and `PlotGeometry`, and the calculations in `math/` |

`lib/plotter.dart` exports the public API with `show`, so that nothing becomes public
by accident. `test/` has the same folders as `lib/src/`.

## From series to pixels

1. `Plot` puts its settings together in a `ResolvedConfig`.
2. The `PlotSampler` turns the series into a `PlotFrame`: the points to draw, the
   points of interest, and a diagnostic for a series that can't be drawn.
3. `StaticPlotPainter` draws the grid, the series, the axes and the labels. What
   follows the pointer has a painter of its own, so that moving the pointer doesn't
   draw the curves again.
4. A gesture changes the `PanZoom` of the controller, and a new frame is sampled:
   coarsely while something moves, and exactly once it stops.

## What is public

- **Say what a user can do, not how it works.** Painters, caches and calculations
  stay internal. `PlotMath` and `PlotGeometry` offer the useful ones.
- **Everything belongs to one plot.** `Plot(renderers:)`, `Plot(sampler:)` change
  that plot alone, and a parser goes in through its sampler. `SeriesRendererRegistry`
  lists the built-in renderers and can't be changed.
- **A series of your own is a full member.** Its renderer can take part in
  snapping, hit tests, automatic zoom and points of interest.
- **Fail loudly when a series is made, and softly when it is sampled.** A
  constructor throws an `ArgumentError`. A formula without a value gives `NaN` and
  leaves a gap, and `PlotController.diagnostic` says why a series is missing.
- **One way for each thing.** Two ways to do the same become one.
- **Constructions are functions, not series.** A midpoint, a tangent or a mirror image
  comes from `PlotGeometry` and goes into a series that exists. That saves a series for
  each construction, and series wrapped around series. What depends on what is up to
  the app.
- **Themes have no JSON.** A theme holds text styles and `AlignmentGeometry`, an open
  class without a fixed format, so a saved theme could lose something without a
  warning. An app saves the few values that its users can change and builds the theme
  from them.
- **Not here:** editors, symbolic algebra, 3D, and saving plots to a file.

## Rules for the code

- A series, a setting or a style is a value: no widgets, no callbacks, and every
  field in `props`.
- A calculation exists once. The two ways of sampling, one value at a time and whole
  lists, share `core/math/` and `frame/`.
- A renderer doesn't import another series' renderer. What several need is in
  `rendering/drawing/`.
- Divide through the helpers in `core/guards.dart` when you lay out a grid or an
  axis. `floor()` and `round()` throw on infinity, and one strange view must not
  stop the plot from drawing.
- A file in `lib/src/` stays under 18,000 bytes. A bigger library is split into
  `part` files beside it, one for each responsibility.

## Checks

`dart run tool/check.dart` runs everything that has to pass. Three of its checks
guard the structure:

- `test/tooling/folder_structure_test.dart` checks the layers, the `part` files and
  the imports, and `test/tooling/file_size_test.dart` the size of the files.
- `tool/public_api.txt` lists the whole public API, and `dart run
  tool/public_api.dart` fails when the code says something else. After a change that
  you meant to make, run it with `--update` and read the difference.
- `tool/docs_links.dart` and `tool/docs_samples.dart` check the links in the docs,
  compile their samples and draw the plots in them.
