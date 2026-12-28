# Extension cookbook

How to add something of your own to a plot. The example app has a page for each kind,
in `example/lib/pages/custom_*_page.dart`.

## 1. Custom series + renderer

```dart
class MySeries extends PlotSeries {
  MySeries(this.value) : super(label: 'mine');
  final double value;
  @override List<Object?> get props => [value, ...baseProps];
}

class MyRenderer extends SeriesRenderer {
  @override
  void render(
    Canvas c,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    final v = (sampled.source as MySeries).value;
    // draw with ctx.mapX / ctx.mapY
  }
}

// Per plot; keep the PlotRenderers in a field so its identity is stable:
Plot(
  spec: PlotSpec(series: [MySeries(3)]),
  renderers: PlotRenderers(series: {MySeries: MyRenderer()}),
)
```

By default the built-in sampler wraps a series it does not know as a plain
`SampledRawSeries` (read `sampled.source`): it is drawn and snappable through
your renderer, but invisible to auto-fit and to point-of-interest cycling. With
the built-in sampler, a series with no renderer is skipped with a
`missingRenderer` diagnostic.

### Taking part in auto-fit and POIs

Override `sample` on the same renderer. It turns your series into a
`SampledSeries` that reports what it contributes, and the sampler calls it for
any series type it has no built-in handling for:

```dart
final class MySample extends SampledSeries {
  const MySample(super.source, this.xExtent, this.yExtent, this.pois);
  @override final ViewportRange? xExtent;       // auto-fit
  @override final ViewportRange? yExtent;
  final List<SampledPoint> pois;
  @override List<SampledPoint> get pointsOfInterest => pois; // tap + [ ] keys
}

class MyRenderer extends SeriesRenderer {
  @override
  SampledSeries? sample(PlotSeries series, SeriesSampleContext context) {
    final s = series as MySeries;
    final scale = context.evaluate('k', 0); // expressions, with live parameters
    return MySample(
      s,
      ViewportRange(-s.value, s.value),
      ViewportRange(-scale, scale),
      [SampledPoint(x: 0, y: 0, valid: true, poiKind: PoiKind.root)],
    );
  }

  @override
  void render(
    Canvas c,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    final sample = sampled as MySample;
    // draw with ctx.mapX / ctx.mapY
  }
}
```

`SeriesSampleContext` gives you `render` (the visible window, canvas size and
config), `parameters`, `parser`, `evaluate(expression, x)` and `interactive`
(true while the plot is moving, so a coarser sample is fine). Rules the engine
relies on:

- Auto-fit reads the extents from a sample taken *before* the window is fitted,
  so they must not depend on the window, and give `xExtent` and `yExtent`
  together. Your extents are merged with those of the built-in series.
- `sample` can run twice per frame when auto-fit is on, so keep it cheap and
  deterministic. If it throws, the frame carries an `engineFault` diagnostic and
  the series falls back to the plain wrapper.
- A POI needs a `poiKind` to be reachable with `[` / `]`; every POI is tappable.
- The hook is not consulted for exact built-in series types, even when you
  override their renderer. A registered subclass of a built-in type can
  supply custom geometry; null preserves its inherited built-in handling.
  Return a consistent sample type for fit and rendering.
- Treat each sample as an immutable snapshot. Return a new sample when
  geometry or POIs change, even if the original series is unchanged. The
  default sampler preserves stable identity for known built-in types, but
  does not use source-only equality to reuse opaque custom samples.
- The default sampler skips hidden series hooks entirely and reserves their
  palette slots with nonpainting `SampledHiddenSeries` markers, not a custom
  sampled type.

## 2. Custom parser

Extend `ExpressionParser`. Only `evaluate` is required. This one adds
`saw(...)` to the default formulas:

```dart
final class SawParser extends ExpressionParser {
  final MathParser _formulas = MathParser();
  static final RegExp _saw = RegExp(r'^saw\((.+)\)$');

  @override
  double evaluate(
    String expression,
    double x, [
    Map<String, double> parameters = const {},
  ]) {
    final inside = _saw.firstMatch(expression)?[1];
    if (inside == null) return _formulas.evaluate(expression, x, parameters);
    final v = evaluate(inside, x, parameters);
    return 2 * (v - v.floorToDouble()) - 1;
  }
}

Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'saw(x/2)')]),
  sampler: SyncExpressionSampler(parser: SawParser()),
);
```

[Formulas](formulas.md#another-parser) lists the members that you can override
as well, such as `inspect` for messages and `evaluateMany` for speed. For one
more function in the usual notation, `MathParser().defineFunction` is enough.

## 3. Custom sampler + sampled data

```dart
final class MySample extends SampledSeries {
  const MySample(super.source);
  @override ViewportRange? get xExtent => const ViewportRange(-3, 4);
  @override ViewportRange? get yExtent => const ViewportRange(-2, 5);
  @override List<SampledPoint> get pointsOfInterest => const [];
}

final class MySampler implements PlotSampler {
  const MySampler();
  @override Future<PlotFrame> sample(PlotSampleRequest r) =>
      SynchronousFuture(PlotFrame(
        series: [for (final s in r.spec.series) MySample(s)],
        revision: r.revision,
      ));
}

Plot(
  spec: PlotSpec(series: [MySeries(3)]),
  sampler: const MySampler(),
  renderers: PlotRenderers(series: {MySeries: MyRenderer()}),
)
```

Every series in the spec becomes a `MySample`, so this renderer's cast to
`MySeries` assumes the spec holds only `MySeries`; a sampler that handles mixed
specs should wrap its own types and delegate the rest.

The `xExtent` / `yExtent` hooks let the sample join frame-based auto-fit;
`pointsOfInterest` makes its POIs reachable. Expression-based auto-fit needs a
parser before sampling, so a custom sampler can supply `PlotFrame.fittedViewport`
directly.

## 4. Widgets of your own

| Callback / widget | Where | Purpose |
|---|---|---|
| `LatexBuilder` | `Plot.latexBuilder` | Draw a `LatexAnnotation` with the LaTeX package of your choice |
| `TextSeriesBuilder` | `Plot.textSeriesBuilder` | Widget-backed text series |
| `LegendLabelBuilder` | `Plot.legendLabelBuilder` | Replace the text of the legend rows |
| `PlotDockButton` / `PlotDockDivider` (`PlotDockItem`) | `Plot.dockItems` | Custom control buttons |
| `PlotOverlay` | `Plot.overlays` | Custom overlay widgets (self-subscribe for signals beyond config/viewport) |

## 5. Chrome passes

```dart
Plot(
  spec: spec,
  renderers: const PlotRenderers.empty()
      .withChrome(ChromeLayer.grid, const MyGrid())
      .withChrome(ChromeLayer.labels, const MyLabels()),
)
```

The same `PlotRenderers` object also carries custom series renderers and
annotation painters, so a plot has one place for all of them. Its override
maps are unmodifiable snapshots; use the non-const constructor or a builder
method to create a new bundle. `const PlotRenderers.empty()` selects the
built-in defaults without custom overrides. Only the three
passes (`ChromeLayer.grid`, `ChromeLayer.axes`, `ChromeLayer.labels`) are
replaceable; title and polar angle labels remain built-in.

## 6. Numerics and guards

Reuse `PlotMath.brentRoot`, `PlotMath.goldenSectionExtremum`, `PlotMath.parabolicVertex`,
`PlotMath.chordDeviation`, `PlotMath.segmentNeedsRefinement`, `PlotMath.riemannRectangles` /
`PlotMath.riemannSum`, `PlotGeometry` and `PlotConic`, the same functions that
plotter uses itself (`PlotProjection` exposes the minimal `mapX` / `mapY` / `mapYForAxis` /
`zoom` surface implemented by `PlotRenderContext`).
`AnnotationPaintGuards.isPlottable` / `claimRect` give custom
annotation painters the same NaN/log and collision handling as built-ins. Both
guards are total: non-finite coordinates are rejected by `isPlottable`, and
`claimRect` accepts arbitrary padding without throwing.

## Custom annotations

Subclass `PlotAnnotation`, then register a typed painter through the per-plot
`withAnnotation` helper (it performs the subtype cast for you):

```dart
final class Beacon extends PlotAnnotation {
  const Beacon(this.x, this.y);
  final double x, y;
  @override List<Object?> get props => [x, y];
}

Plot(
  spec: spec,
  annotations: const [Beacon(0, 0)],
  renderers: PlotRenderers().withAnnotation<Beacon>(
    (canvas, ctx, beacon) {
      if (!AnnotationPaintGuards.isPlottable(
          beacon.x, beacon.y, ctx.config.scale)) return;
      canvas.drawCircle(
        Offset(ctx.mapX(beacon.x), ctx.mapY(beacon.y)),
        7,
        Paint()..color = Colors.orange,
      );
    },
  ),
)
```

A throwing painter is reported via `FlutterError.reportError` and skipped;
it cannot abort the rest of the annotation pass.

Custom annotations are **canvas-only** and are not announced by the screen
reader. If a host annotation carries meaning, pair it with a `PlotOverlay`
that provides semantics (see [Overlays](overlays.md#custom-overlay-widgets)).

## Accessibility for custom types

A type of your own is a "Series" to a screen reader, and `Series 3` in the legend when
it has no label. Give it a name in `PlotLocalizations.seriesKindLabel`:

```dart
class MyTexts extends PlotLocalizations {
  const MyTexts();

  @override
  String seriesKindLabel(PlotSeries series) =>
      series is MySeries ? 'Construction' : super.seriesKindLabel(series);
}

const app = MaterialApp(
  localizationsDelegates: [
    PlotLocalizationsDelegate({'en': MyTexts()}),
  ],
);
```

If a formula says best what it is, override `PlotSeries.defaultLabel` instead. See
[Localization](localization.md).

## What stays closed

The painters, the caches and the internal calculations are not public, so that they can
become faster without breaking your app. [How the package is
built](architecture.md#what-is-public) says what is public and why.
