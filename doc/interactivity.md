# Interactivity

Pointer, keyboard, and gesture interaction.

## Draggable parameters

Bind named parameters in your expressions to draggable anchors on the
canvas. The user drags the anchor and the expressions re-sample.

```dart
Plot(
  spec: PlotSpec(series: [
    FunctionSeries(expression: 'a * sin(b * x)'),
  ]),
  parameters: const PlotParameters({
    'a': 2.0,
    'b': 0.5,
  }),
  draggablePoints: const [
    DraggablePoint(
      xParam: 'a',
      yParam: 'b',
      color: Colors.deepPurple,
    ),
  ],
  controller: controller,
);

// Listen to what a drag changes.
controller.signals.parameters.addListener(() {
  final p = controller.parameters;
  // 'a' and 'b' updated; wire to your sliders, audio, etc.
  print(p);
});
```

`DraggablePoint.xParam` and `yParam` are the names of the variables
in `PlotParameters`. The point is drawn at the parameter values you pass in
`Plot(parameters:)`. Avoid reserved
math constants and curve variables (`e`, `pi`, `x`, `t`, `theta`) as parameter
names; pass `label:` (e.g. `'A'`, `'B'`, `'C'`, or `''` to hide) when you want a
display label distinct from `xParam`.

A drag does **not** change those values by itself: it publishes the new bundle on
`controller.signals.parameters`, and you feed it back through the prop. Without
a controller there is nothing to read the drag from, so draggable points need
one:

```dart
final _controller = PlotController();
var _params = const PlotParameters({'a': 0.0, 'b': 0.0});

// initState: the signal is valid before the plot exists.
_controller.signals.parameters.addListener(
  () => setState(() => _params = _controller.parameters),
);

Plot(
  spec: spec,
  parameters: _params, // <- the plot re-samples when this changes
  draggablePoints: const [DraggablePoint(xParam: 'a', yParam: 'b')],
  controller: _controller,
)
```

### Constrained dragging and gliders

Set `dragMode` to restrict motion: `DragMode.horizontal` pins y,
`DragMode.vertical` pins x, and `DragMode.alongSeries` projects the
cursor onto the nearest point of the series whose `id` matches `seriesId`
(the plot's existing snap machinery does the projection). The default
`DragMode.free` moves both coordinates. `labelAnchor` places the handle's
label (`above`, `below`, `left`, `right`) around the marker:

```dart
DraggablePoint(
  xParam: 'ax',
  yParam: 'ay',
  label: 'A',
  dragMode: DragMode.alongSeries,
  seriesId: 'f', // FunctionSeries(id: 'f', ...)
  labelAnchor: LabelAnchor.right,
)
```

### Snapping to the grid

`snapMode` says what a dragged point jumps to:

| Value | Behavior |
|---|---|
| `DragSnapMode.off` | Nothing: it stays under the pointer (default) |
| `DragSnapMode.snapToGrid` | A crossing of the grid that is within 10 pixels |
| `DragSnapMode.lockToGrid` | Always the nearest crossing, so it moves in steps |
| `DragSnapMode.automatic` | A series within 10 pixels, or else a crossing within 10 pixels |

```dart
DraggablePoint(
  xParam: 'ax',
  yParam: 'ay',
  snapMode: DragSnapMode.lockToGrid,
  snapToMinorGrid: true,
)
```

The crossings are the ones on the screen: of rings and spokes on a `PolarGrid`, of
all three directions on an `IsometricGrid`, and of the decades on a logarithmic
axis. `snapToMinorGrid` adds the minor lines that are visible. A plot with `NoGrid`
has nothing to snap to.

The `dragMode` comes first. A point that only moves sideways snaps to the vertical
lines alone, and one that slides along a series never leaves it. In `automatic`
mode, a series whose formulas use the point's own parameters doesn't count: a
circle through the point would hold it in place.

## Drawing and moving shapes

A `PlotTool` takes over the taps and the drags on the canvas, for an app in which
the user draws a line, moves a circle or erases something. The plot tells the tool
where the pointer is; the app decides what happens.

```dart
class SegmentCanvas extends StatefulWidget {
  const SegmentCanvas({super.key});

  @override
  State<SegmentCanvas> createState() => _SegmentCanvasState();
}

class _SegmentCanvasState extends State<SegmentCanvas> {
  final segments = <SegmentSeries>[];
  Offset from = Offset.zero;

  SegmentSeries segmentTo(Offset to) => SegmentSeries(
    start: PlotPoint.fromOffset(from),
    end: PlotPoint.fromOffset(to),
  );

  @override
  Widget build(BuildContext context) => Plot(
    spec: PlotSpec(series: List.of(segments)),
    tool: PlotTool(
      onDragStart: (pointer) {
        from = pointer.snapped;
        setState(() => segments.add(segmentTo(from)));
        return true; // this drag draws; the view stays where it is
      },
      onDragUpdate: (pointer) =>
          setState(() => segments.last = segmentTo(pointer.snapped)),
    ),
  );
}
```

Each callback gets a `PlotPointer`:

| Field | What it is |
|---|---|
| `canvas` | The position in logical pixels from the top left corner of the plot |
| `world` | The same position in data coordinates |
| `snapped` | `world`, or the crossing of the grid next to it; see `PlotTool.snapMode` |
| `hit` | The series there, or `null`; also when the pointer is inside a filled shape |

`onTap` and `onDragStart` return whether the tool wants the gesture. With `false`,
the plot does what it always does: it selects the series or moves the view. So a
tool that moves shapes returns `pointer.hit != null`, and a drag beside every
shape still moves the view. Two fingers always zoom, the wheel does too, and the
handles of `draggablePoints` come before the tool.

Set `tool` to `null` when the user is done. The *Drawing Tools* page of the
[example](../example) draws segments, circles and curves, and moves several at once. How a line
drawn by hand becomes a smooth curve is in
[Bézier curves](series.md#bézier-curves).

For positions outside a gesture, as for a menu next to a shape or a selection
with a box, see [coordinates and hit tests](controller.md#coordinates-and-hit-tests).

## Selecting several series

A tap selects one series, and the others fade. With `enableMultiSelect` the reader
can choose more than one:

| | Adds one, or takes it out again |
|---|---|
| Mouse | A click with `Shift`, `Ctrl` or `Cmd` held down. Without a key it selects one alone |
| Finger | Every tap |
| Legend, also with the keyboard or a screen reader | Every press on a row |

A tap beside every series, or `Esc`, lets go of all of them. `controller.selectedSeries`
is the list, `isSelected` says whether one is in it, and `selectSeries` and
`toggleSeries` change it. Give each series an `id`, so that it stays selected while it is
edited.

What happens to them is up to the app, because the series are its own. `transformedBy`
moves, turns, mirrors and scales a shape, points, data, vectors, a text or a picture:

```dart
class ShapeEditor extends StatefulWidget {
  const ShapeEditor({super.key});

  @override
  State<ShapeEditor> createState() => _ShapeEditorState();
}

class _ShapeEditorState extends State<ShapeEditor> {
  final controller = PlotController();
  var nextId = 2;
  var shapes = <PlotSeries>[
    CircleSeries(center: PlotPoint.zero, radius: '1', id: 0),
    PolygonSeries.regular(center: PlotPoint.at(3, 1), radius: '1', sides: 5, id: 1),
  ];

  void transform(PlotTransform transform) => setState(() {
    shapes = [
      for (final shape in shapes)
        // A curve that a formula describes can't be moved: that gives null.
        controller.isSelected(shape)
            ? shape.transformedBy(transform) ?? shape
            : shape,
    ];
  });

  void moveRight() => transform(const PlotTransform.translation(Offset(1, 0)));
  void turn() => transform(PlotTransform.rotation(pi / 6));
  void mirror() => transform(PlotTransform.reflection((Offset.zero, const Offset(0, 1))));

  void copy() {
    const beside = PlotTransform.translation(Offset(0.5, -0.5));
    final copies = [
      for (final shape in controller.selectedSeries)
        ?shape.transformedBy(beside, id: nextId++),
    ];
    setState(() => shapes = [...shapes, ...copies]);
    controller.selectSeries(copies);
  }

  void delete() => setState(
    () => shapes = shapes.where((s) => !controller.isSelected(s)).toList(),
  );

  @override
  Widget build(BuildContext context) => Plot(
    controller: controller,
    spec: PlotSpec(series: shapes),
    interaction: const PlotInteraction(enableMultiSelect: true),
  );
}
```

`then` makes one transform of several, and `inverse` takes it back. Points and sizes
that follow parameters still do. To move the shapes with a drag, use a `PlotTool` and
apply the whole way to the shapes as they were when the drag began, as the *Drawing
Tools* page of the [example](../example) does.

A box that selects everything inside is a `PlotTool` too:

```dart
PlotTool selectionBox(
  PlotController controller,
  void Function(RectangleSeries? box) show, // add it to the spec, or take it out
) {
  late PlotPointer from;
  Rect boxTo(PlotPointer to) => Rect.fromPoints(from.canvas, to.canvas);
  return PlotTool(
    onDragStart: (pointer) {
      from = pointer;
      return true;
    },
    onDragUpdate: (pointer) {
      final box = Rect.fromPoints(from.world, pointer.world);
      if (box.isEmpty) return;
      show(
        RectangleSeries(
          center: PlotPoint.fromOffset(box.center),
          width: '${box.width}',
          height: '${box.height}',
          filled: true,
          showInLegend: false,
          id: 'box',
        ),
      );
    },
    onDragEnd: (pointer) {
      final inside = controller.hitTestRect(boxTo(pointer));
      controller.selectSeries(inside.where((series) => series.id != 'box'));
      show(null);
    },
  );
}
```

## Gestures

Drag to move, pinch or scroll to zoom, double-tap to go back, and draw a box
with Shift held down to zoom to it. What is under the finger or the pointer
stays there, on log axes too.

The wheel zooms around the pointer. The page behind the plot scrolls instead
when the plot can't zoom any further, or with `enableScrollZoom: false`, which
is the better choice for a plot in a long page. On a phone, a drag on the plot
moves the plot and not the page: use `enablePan: false` or
`PlotInteraction.none` where that gets in the way.

## Keyboard shortcuts

When `PlotInteraction.enableKeyboard: true` (default) and the plot has
focus, the following are bound:

| Key | Action |
|---|---|
| Arrow keys | Move the view, by a twentieth of it for each press |
| `+` / `-` | Zoom in / out |
| `R` | Reset viewport |
| `[` / `]` | Select previous / next sampled POI (roots, intersections, extrema) |
| `Ctrl/Cmd + Z` | Undo last viewport change |
| `Ctrl/Cmd + Shift + Z` / `Ctrl + Y` | Redo |
| `?` | Toggle the help |
| `Esc` | Close the help, else let go of the selection, else leave the fullscreen page |

`Tab` goes to the plot, to its draggable points, to the rows of the legend and to its
buttons, and then on to the page. `Enter` and `Space` press what it is on. The arrow
keys move a draggable point that has the focus: to the next round number, by a tenth
of that with `Shift`, and to the next place that its `dragMode` and `snapMode` allow.

`Esc` goes on to the app when there is nothing to close, and so do Y and Z without
Ctrl or Cmd. The first press of a bracket selects the first point of interest and the
next ones go around all of them. A screen reader reads each one out.

The tooltips of the buttons show the keys that do the same. A
`PlotDockItem(shortcut: 'M')` of your own does so too.

`Reset View` returns to the default viewport (smart-default, manual,
or fitted bounds with identity pan/zoom). The reset button, R shortcut
and double-tap reset use the same home bounds. `Fit to Data` (Home) fits
all visible series into a temporary viewport — infinite waves are
capped by percentile instead of fitted literally — and a later Reset
still returns to the default. Both move there, and both can be undone. Hide the
Home button with
`PlotInteraction(showFitButton: false)`.

Tap the plot once to give it focus, or call
`controller.requestKeyboardFocus()` programmatically.

The keys do what the plot allows: without `enablePan` the arrows are left to the
page, and without `enableZoom` so are `+` and `-`. Combinations with Ctrl, Cmd or
Alt that aren't in the table always go to the app or the browser.

## Undo / Redo

`PlotController.undo()` and `PlotController.redo()` animate the
viewport back to a prior or forward to a re-applied state. The
history is bounded (50 entries) and is recorded automatically
at the end of every pan/zoom gesture, when the wheel comes to rest, and
before every reset. Recording a new state — even one identical to the
current snapshot — clears the redo stack, so a new gesture cannot leave
a stale forward branch reachable.

```dart
controller.undo();   // returns the new PanZoom, or null
controller.redo();   // returns the new PanZoom, or null
controller.canUndo;  // bool
controller.canRedo;  // bool
```

Keyboard pans, dock-button zooms, and double-tap resets route through
`animatePanZoom`, whose completion records history automatically — they are
undoable with no extra work, and so are `zoomIn`, `zoomOut`, `fitToData` and
`zoomToRegion`. Raw `mutatePanZoom` calls are NOT recorded automatically. If you
want them undoable, call `controller.recordPanZoomHistory()` before / after the
change.

Whether there is anything to undo or redo is `controller.canUndo` /
`controller.canRedo`; `controller.undo()` and `controller.redo()` return the
viewport they restored (or `null`). The history stack itself is internal.

## Pinch zoom indicator

A small "x1.0" pill appears near the focal point while the user
is mid-pinch, hiding when the gesture ends. The label updates
every frame as the zoom level changes. No setup required — the
overlay is mounted automatically in the plot's overlay stack.

## Unbounded pan and zoom (graphing-calculator mode)

By default, pan is clamped to roughly `±1.5 × the configured
ViewportSpec range` and zoom is clamped to `PlotInteraction.minZoom /
PlotInteraction.maxZoom`. This is the "graphing paper" behavior — the user
can't pan off the configured world.

For Desmos / GeoGebra style — infinite pan and zoom — flip the two
flags on `PlotInteraction`:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)/x')]),
  interaction: const PlotInteraction(
    unboundedPan: true,
    unboundedZoom: true,
  ),
)
```

Or use the convenience constant:

```dart
Plot(spec: spec, interaction: PlotInteraction.unbounded)
```

The two flags are independent, so a plot can have unbounded zoom and still keep
the pan within its bounds.

## Deferred series update during pan

For heavy series that are expensive to re-render, defer the
series update until the pan gesture ends:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  interaction: const PlotInteraction(deferSeriesUpdateDuringPan: true),
)
```

When `true`, the series rendering is held at the pre-pan position
until panning ends. Default `false`.

## Tangent line on snap

When the cursor snaps to a curve, draw the tangent line at the snap
point. The slope is measured between the sampled points next to it.

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  interaction: const PlotInteraction(showTangentOnSnap: true),
)
```

Off by default. Has no effect when `enableSnapToCurve` is `false` or when
no curve is under the cursor.

## Points of interest (POI) visibility

Controls when POI markers (roots, intercepts, extrema) are rendered:

```dart
Plot(
  spec: PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]),
  interaction: const PlotInteraction(
    poiVisibility: PoiVisibility.always,
    enableSnapToCurve: true,
  ),
)
```

| Value | Description |
|---|---|
| `PoiVisibility.none` | POIs are never shown |
| `PoiVisibility.onSelected` | POIs are only visible on the currently selected series (default) |
| `PoiVisibility.always` | POIs are permanently visible for all series |

A series can opt out of (or into) the plot-wide mode with
`SeriesStyle(showPois: ...)`: `false` never shows its POIs, `true` shows them where
the mode allows, and leaving it unset follows the mode. Colouring or otherwise
styling a series does not change this.

POI visibility requires `PlotInteraction.enableSnapToCurve: true` — snap
math always uses POI points internally regardless of this setting. Only
markers that are actually drawn can be tapped; hit testing uses a small
canvas-space radius around each labeled marker and falls back to the generic
curve hit when no marker is nearby.

## POI detail card

When the reader taps a labeled point of interest, `PoiDetailCardOverlay` shows what
it is and where, in a card over the plot:

```dart
Plot(
  spec: PlotSpec(series: [
    FunctionSeries(
      expression: 'sin(x)',
      style: const SeriesStyle(showPois: true),
    ),
  ]),
  overlays: const [PoiDetailCardOverlay()],
)
```

Its `position` puts the card elsewhere. For a view of your own outside the plot,
listen to the controller:

```dart
ValueListenableBuilder(
  valueListenable: controller.signals.activePoi,
  builder: (context, poi, _) =>
      Text(poi == null ? '' : '${poi.point.x}, ${poi.point.y}'),
)
```

## Next

- [Controller →](controller.md) — `PlotController`, viewport state and animation
- [Overlays →](overlays.md) — dock items, custom overlays, POI card adapter
