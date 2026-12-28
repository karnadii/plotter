# Overlays

Dock buttons, custom widgets, and shared positioning in the plot's overlay stack.

## Custom control dock items

Replace the default zoom / reset / fullscreen / help buttons with
your own list of `PlotDockItem`s. When `Plot.dockItems` is non-null, the
built-in items are hidden and the dock renders only yours in order.

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  dockItems: [
    PlotDockButton(
      icon: Icons.center_focus_strong,
      tooltip: 'Recenter',
      onPressed: () => controller.fitToData(),
    ),
    PlotDockButton(
      icon: Icons.screenshot_monitor,
      tooltip: 'Screenshot',
      onPressed: () async {
        final bytes = await controller.toPng(
          devicePixelRatio: 3,
          legend: PlotImageLegend.below,
        );
        if (bytes != null) {/* ... save bytes ... */}
      },
    ),
    const PlotDockDivider(),
    PlotDockButton(
      icon: Icons.share,
      tooltip: 'Share',
      enabled: false,             // disabled state matches built-in buttons
      onPressed: () {},
    ),
  ],
)
```

Each `PlotDockButton` carries an `icon` (Material `IconData`), a
`tooltip`, an `onPressed` callback, and an `enabled` flag (defaults
to `true`). `const PlotDockDivider()` renders a thin
separator between button groups. Spacing between buttons uses
`ControlDockStyle.buttonSpacing`; dividers self-pad via
`dividerPadding`, so no extra gap is needed around them.

Pass an empty list (`dockItems: const []`) to hide the dock entirely.
Pass `null` (the default) to get the built-in zoom / reset / fullscreen
/ help buttons.

## Custom overlay widgets

Beyond replacing the dock, you can mount your own widgets in the
plot's overlay stack via `Plot.overlays`. Each `PlotOverlay` is an
abstract class whose `build(context, plot)` method the plot calls
whenever the view changes. The overlay positions itself in there with
`Align`, `Positioned`, or any layout widget you prefer:

```dart
class Watermark extends PlotOverlay {
  const Watermark();

  @override
  Widget build(BuildContext context, PlotOverlayContext plot) {
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 0, 12, 8),
          child: Text(
            '© My Lab',
            style: const TextStyle(
              color: Colors.white24,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  overlays: [const Watermark()],
)
```

The plot builds overlays again whenever the view changes, and gives them a
`PlotOverlayContext`:

| Member | What it is |
|---|---|
| `view` | What is shown and where: `mapX`, `mapY`, `unmapX`, `unmapY`, `dataRect`, `size` |
| `config`, `panZoom` | The settings with the theme, and how far the reader moved and zoomed |
| `frame` | The sampled series, null before the first ones are there |
| `pointer` | Where the pointer is, as a listenable |
| `activePoi`, `clearPoiSelection` | The selected point of interest, and how to let go of it |

So a label that stays on a point of the graph is:

```dart
class Vertex extends PlotOverlay {
  const Vertex();

  @override
  Widget build(BuildContext context, PlotOverlayContext plot) => Positioned(
    left: plot.view.mapX(2),
    top: plot.view.mapY(-1),
    child: const IgnorePointer(child: Text('Lowest point')),
  );
}
```

Buttons in an overlay react at once. A drag that starts on an overlay still
moves the plot, unless the overlay takes drags itself.

For shared positioning of built-in overlays (legend, readout, dock),
use `PlotOverlayPosition.anchored(...)` on the corresponding sub-style
field (`LegendStyle.position`, `CoordinateReadoutStyle.position`, etc.) — see
[Positioning overlays](#positioning-overlays).

## Ready-made overlays

```dart
Plot(
  spec: spec,
  overlays: const [
    ProbeOverlay(),          // the values under the pointer, next to it
    PoiDetailCardOverlay(),  // a card for the selected point of interest
  ],
)
```

`ProbeOverlay(labelBuilder: ...)` writes its own text, for example `f(x)`, and
`PoiDetailCardOverlay(position: ...)` puts the card elsewhere. For a view outside
the plot, listen to `controller.signals.activePoi`: see
[Interactivity → POI detail card](interactivity.md#poi-detail-card).

## Positioning overlays

Every overlay sub-style (`legend`, `coordinateReadout`, `controlDock`,
`helpOverlay`, `pinchZoomOverlay`) exposes a `position` field
typed `PlotOverlayPosition`. The sealed class has two variants:

```dart
// Corner-anchored — alignment + margin from that edge.
const PlotOverlayPosition.anchored(
  alignment: Alignment.topRight,
  margin: EdgeInsets.all(8),   // default
)

// Tracks a live canvas point set by the overlay (selected series,
// pinch focal). Margin nudges from the live point.
const PlotOverlayPosition.following(margin: EdgeInsets.zero)
```

Move the legend to the bottom-left, push the dock away from the corner,
or pin the pinch-zoom readout to a different anchor without
subclassing:

```dart
Plot(
  spec: spec,
  theme: PlotTheme.dark().copyWith(
    legend: const LegendStyle(
      position: PlotOverlayPosition.anchored(
        alignment: Alignment.bottomLeft,
        margin: EdgeInsets.fromLTRB(12, 12, 12, 64),
      ),
    ),
    controlDock: const ControlDockStyle(
      position: PlotOverlayPosition.anchored(
        alignment: Alignment.topLeft,
      ),
    ),
  ),
)
```

An overlay keeps its own size and has at most the room between its margins. An
overlay of your own positions itself in `build` with `Align`, `Positioned` or
`PositionedOverlay`, which takes a `PlotOverlayPosition`.

### Small plots

The legend covers at most 60 % of the width and half of the height. A longer one
scrolls, and wide labels end in an ellipsis: `LegendStyle.maxExtent` changes
that. The buttons use a second column where the plot is too low for one. The
title of a plot has room of its own above the data, so nothing lies on it.

## Next

- [Interactivity →](interactivity.md) — POI visibility, POI detail card
- [Styling →](styling.md) — themes, axes, grid
