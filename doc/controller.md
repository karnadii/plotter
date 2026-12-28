# Controller

Driving the plot imperatively and observing its state.

## Vocabulary: viewport vs pan/zoom

Two different things are easy to confuse, so they have different names:

- **Viewport** (`ViewportSpec`) is the *authored frame*: the bounds you pass as
  `Plot(viewport:)`. The ones you leave out are
  [fitted to the series](getting-started.md#which-part-is-shown).
- **Pan/zoom** (`PanZoom`) is what the *user* has done on top of that frame:
  `zoom`, `panX`, `panY`. `controller.panZoom`, `controller.signals.panZoom`,
  `Plot.initialPanZoom` and `PlotSampleRequest.panZoom` are all this type.

The bounds actually on screen are `controller.renderedBounds` (a `ViewportSpec`).

## PlotController

Keep a `PlotController` in the parent widget’s state and pass it to `Plot` in
`build`. The [zoom example](../README.md#interactivity) shows the complete widget
and where to dispose the controller.

You can register listeners before the plot mounts.

```dart
controller.signals.panZoom.addListener(() => print(controller.panZoom));
```

Once the plot has mounted, call the controller from an event handler. For
example, this button fits the view to the data.

```dart
FilledButton(
  onPressed: () => controller.fitToData(),
  child: const Text('Fit to data'),
)
```

The controller is a `ChangeNotifier` too, but it only notifies when a plot attaches
or detaches (`isAttached`). Everything the plot *publishes* arrives through
`controller.signals`. View commands throw a `StateError` until a `Plot` has
mounted and attached. Wait for layout before reading `renderedBounds`. The controller
survives rebuilds, so you can hold it in a parent widget's state and the same
instance stays attached as the child rebuilds.

`PanZoom` is the runtime pan/zoom state (`zoom`, `panX`, `panY`).
It composes with `ViewportSpec` (the config) — pan/zoom is applied on top
of the config bounds. Use `controller.animatePanZoom(target)` to
animate a pan/zoom transition.

### Why a series did not draw (and sampler failures)

A frame can be incomplete for several reasons: an expression that does not parse,
a series with no renderer, a degenerate range, or a `PlotSampler` that threw.
`controller.diagnostic` is the current `PlotFrameDiagnostic` (or `null` when the
frame is fine), and `controller.signals.diagnostic` is its listenable. It is owned
by the controller, so it is valid before the plot attaches and keeps its value and
listeners across fullscreen. It notifies only when the diagnostic changes.

When a sampler throws, the plot still swallows the error and renders an empty
frame so the UI keeps running, and the failure is reported here as
`PlotFrameFailureCause.samplerThrew` with the original exception on
`d.error` (and `d.stackTrace`). There is no separate error callback.

```dart
ValueListenableBuilder<PlotFrameDiagnostic?>(
  valueListenable: controller.signals.diagnostic,
  builder: (context, d, _) => d == null
      ? const SizedBox.shrink()
      : Text(d.message), // says which formula and what is wrong
)
```

Route on `d.cause` (`PlotFrameFailureCause.expressionInvalid`,
`missingRenderer`, `rangeDegenerate`, ...), not on the message text.
A formula that can be read but has no value in view, such as `ln(-1)`, reports
nothing. [Why a series is missing](sampling.md#why-a-series-is-missing) lists all
the causes.

### Per-curve hover tooltip

`controller.cursorSnap` is the point of a curve next to the pointer, or `null` when
no curve is near or `PlotInteraction.enableSnapToCurve` is off. A `SnapResult` has
the `series`, the place `x` and `y` in data coordinates, and `pixelDistance`, how
far the pointer is from the curve.

To show it somewhere else in your app, listen to `controller.signals.cursorSnap`:

```dart
Column(
  children: [
    Expanded(
      child: Plot(
        spec: PlotSpec(series: [
          FunctionSeries(expression: 'sin(x)', label: 'Sine'),
          FunctionSeries(expression: 'cos(x)', label: 'Cosine'),
        ]),
        controller: controller,
      ),
    ),
    ValueListenableBuilder<SnapResult?>(
      valueListenable: controller.signals.cursorSnap,
      builder: (context, snap, _) => Text(
        snap == null
            ? ''
            : '${snap.series.label}: '
                  '${snap.x.toStringAsFixed(3)}, ${snap.y.toStringAsFixed(3)}',
      ),
    ),
  ],
)
```

For a label that follows the pointer on the plot, use
[`ProbeOverlay`](overlays.md#ready-made-overlays).

### Coordinates and hit tests

```dart
// Data coordinates to pixels from the top left corner of the plot, and back.
final corner = controller.worldToCanvas(const Offset(2, 3));
final point = controller.canvasToWorld(corner);

// The nearest crossing of the grid that is on the screen.
final crossing = controller.snapToGrid(const Offset(1.9, 3.2));

// The series at a position, and the ones inside a box.
final hit = controller.hitTest(corner)?.series;
final boxed = controller.hitTestRect(const Rect.fromLTWH(0, 0, 200, 100));
```

`hitTest` finds the nearest line or point within `radius` pixels, or else the
topmost filled shape there. `hitTestRect` finds the series that are drawn entirely
inside the box, so never a line or a function, which leave the view. For a series
on the right axis, pass `yAxis: YAxisSide.right` to the two conversions.

They all describe the plot as it is on the screen, so they throw a `StateError`
before it has been laid out. For taps and drags, a
[`PlotTool`](interactivity.md#drawing-and-moving-shapes) gives you the same with
no gesture detector of your own.

### The selection

```dart
final first = controller.selectedSeries.firstOrNull; // the list is empty for none
final isIt = first != null && controller.isSelected(first);

controller.selectSeries(controller.hitTestRect(Offset.zero & const Size(200, 100)));
controller.selectSeries(const []); // lets go of all
```

There is at most one selected series unless you turn on
`PlotInteraction.enableMultiSelect`: see
[selecting several series](interactivity.md#selecting-several-series).
`controller.selectedSeries` has every series as the plot shows it now, also when you
edited it after it was selected. A series that you delete is no longer selected.

## PanZoom state and animation

`PlotController` is the runtime pan/zoom handle. Read:

```dart
final vp = controller.panZoom;
// vp.zoom, vp.panX, vp.panY
```

Imperative verbs (all on `PlotController`):

```dart
controller.zoomIn();
controller.zoomOut();
controller.resetViewport();
controller.mutatePanZoom((_) => const PanZoom(zoom: 1.5, panX: 0.1, panY: -0.2));
// The same, but it takes 300 ms to get there and can be undone.
controller.animatePanZoom(const PanZoom(zoom: 1.5, panX: 0.1, panY: -0.2));

// Ask for a region of the plane instead of working out a pan/zoom:
controller.zoomToRegion(xMin: 2, xMax: 6, yMin: -1, yMax: 3);
```

`zoomToRegion` shows the world rectangle fully and centred. Pan/zoom has a
single zoom for both axes, so a region whose shape differs from the plot is
fitted by its larger relative extent and the other axis gets extra margin; it
is never stretched. An animated move is recorded in the undo history like a
gesture, `animate: false` jumps without recording (like `mutatePanZoom`), and
a non-finite or empty region throws `ArgumentError`. To set the exact authored
window, change `Plot(viewport:)`: the prop is the *authored frame* (changing
it resets pan/zoom), the controller owns *navigation* inside it.

Subscribe:

`controller.signals` is the one channel for observing a plot (there are no
widget-level `onViewportChanged` / `onParametersChanged` callbacks, so events
never arrive through two routes). It is **valid from construction**: subscribe in
`initState`, before any `Plot` exists. The instance never changes, listeners
survive detach, re-attach, fullscreen and hot reload, and while no plot is
attached each signal sits at its resting value (`null`, empty, the basic cursor,
or the last viewport / parameters / selection the controller holds).
`controller.panZoom`, `cursorSnap`, `activePoi`, `frame` and `diagnostic` are
readable at any time for the same reason.

```dart
class ZoomLevel extends StatefulWidget {
  const ZoomLevel({super.key, required this.controller});
  final PlotController controller;

  @override
  State<ZoomLevel> createState() => _ZoomLevelState();
}

class _ZoomLevelState extends State<ZoomLevel> {
  @override
  void initState() {
    super.initState();
    // Works before the plot exists: there is no need to wait for it.
    widget.controller.signals.panZoom.addListener(_onViewport);
  }

  @override
  void dispose() {
    widget.controller.signals.panZoom.removeListener(_onViewport);
    super.dispose();
  }

  void _onViewport() => setState(() {});

  @override
  Widget build(BuildContext context) =>
      Text('${widget.controller.panZoom.zoom.toStringAsFixed(1)}x');
}
```

The signals are `panZoom`, `parameters`, `selectedSeries`, `cursorSnap`,
`activePoi`, `hoveredPoi`, `pinnedPois`, `selectedSeriesPosition`, `cursor`
(the mouse-cursor *shape*), `pointer` (the canvas-space pointer position), `frame` (the latest sampled `PlotFrame`, compared by
identity, so it fires on every sampling pass) and `diagnostic`. `panZoom` fires
on every frame of a drag or animation, so debounce it if you only need the
settled value.

**Naming rule.** Where the controller has a plain getter for a signal it has the
same name: `controller.panZoom` / `signals.panZoom`, `parameters`, `selectedSeries`,
`cursorSnap`, `activePoi`, `frame` and `diagnostic`. Read the getter for the
value, listen to the signal for changes.

```dart
// Reactive read: rebuild the widget on every viewport change.
ListenableBuilder(
  listenable: controller.signals.panZoom,
  builder: (context, _) {
    final vp = controller.panZoom;
    return Text('zoom: ${vp.zoom.toStringAsFixed(2)}');
  },
)

// Imperative subscription via addListener.
void onViewportChanged() {
  final vp = controller.panZoom;
  debugPrint('pan/zoom: ${vp.zoom}, ${vp.panX}, ${vp.panY}');
}
controller.signals.panZoom.addListener(onViewportChanged);
// signal.removeListener(onViewportChanged) when done
```

`controller.mutatePanZoom((panZoom) => ...)` sets a pan and zoom that you worked out
yourself. It stays within the limits of `PlotInteraction`, and values that aren't
finite are replaced: a pan by 0 and a zoom by 1. `PanZoom.clamp(panZoom, config)`
does the same without a plot. Such a move isn't in the undo history; see
[Undo / Redo](interactivity.md#undo--redo).

## Linked pan/zoom

`LinkedPanZoomGroup` synchronizes pan/zoom across independent plots — for
example to keep the x axes together in stacked views of `f`, `f'` and
`f''`:

```dart
final function = PlotController();
final derivative = PlotController();
final group = LinkedPanZoomGroup(linkZoom: true, linkPanX: true)
  ..add(function)
  ..add(derivative);
// later, when the widgets are disposed:
group.dispose();
```

Register each plot's `PlotController` (members that are not attached yet are
skipped); when one plot's pan/zoom changes, the linked
components (`zoom`, `panX`, and optionally `panY`) are copied to the
others. Re-entrant notifications are suppressed, so any number of members
settles in one pass. Each plot keeps its own `ViewportSpec`/config — only the
dynamic `PanZoom` is shared. Y pan is unlinked by default.

## Next

- [Interactivity →](interactivity.md) — undo/redo, keyboard, POI
- [Export →](export.md) — PNG / image export via the controller
