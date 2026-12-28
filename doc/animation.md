# Animation

A plot animates when something in it changes from one frame to the next. You own the
clock, and the plot draws what you give it.

| What moves | How |
|---|---|
| Numbers in formulas | `ParameterAnimation`, or your own `AnimationController` with new `PlotParameters` |
| A curve that draws itself | `SeriesTraceAnimation` |
| Shapes and data | The same parameters, as every `PlotPoint` can use them, or a new `DataSeriesTransform` |
| The view | `controller.animatePanZoom`, or `controller.zoomToRegion` |

[Getting started](getting-started.md#animated-parameters-sliders) has sliders and the
two widgets.

## A plot that moves by itself

```dart
class _Demo extends StatefulWidget {
  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ParameterAnimation(
    animation: controller,
    parameters: const [
      AnimatedParameter(name: 'phase', min: 0, max: 2 * pi),
      AnimatedParameter(
        name: 'r',
        min: 0.5,
        max: 1.5,
        reverse: true,
        phaseOffset: 0.25,
      ),
    ],
    builder: (params) => Plot(
      spec: PlotSpec(
        series: [
          ParametricSeries(
            xExpression: 'r*cos(3*t + phase)',
            yExpression: 'r*sin(4*t - phase)',
            tMax: '4 * pi',
          ),
        ],
      ),
      parameters: params,
    ),
  );
}
```

An angle that has gone all the way round can start again without a jump. Anything
else needs `reverse: true`, which goes from `min` to `max` and back within one cycle.
Let the animation itself only run forward then, with `repeat()`.

## Moving the view

Home, Reset, undo, the zoom buttons and `zoomToRegion` take 300 ms to get where they
go. The place they zoom to stays in view on the way, however deep the zoom is.

- **A new move starts where the old one is**, and a finger or the wheel stops it.
- **`mutatePanZoom` and a new `viewport` are there at once**, and end a move that is
  still running.
- **New series leave the view alone** once someone zoomed or moved it, or while a
  finger holds something in it. Reset then shows the new ones. If they are somewhere
  else entirely, the plot goes there.

## Less motion

People who get dizzy or distracted can ask their device for less motion. The view
then arrives at once, and `SeriesTraceAnimation` shows the whole curve at rest.

An animation of your own is yours to stop. `MediaQuery.disableAnimationsOf(context)`
tells you when, and a pause button next to anything that moves for more than five
seconds helps everyone else. `SeriesTraceAnimation` has `playing:` for that button.

## Keep it smooth

- **Put what changes in `PlotParameters`, not in the formula.** A formula is read
  once and then used again. A new text has to be read again in every frame.
- **Move the view with the controller.** A new `ViewportSpec` in every frame works
  too, but does more.
- **Leave quality to the plot.** While something moves it samples curves more
  coarsely, and with more than eight moving curves more coarsely still. It draws
  them exactly 120 ms after the last change.
- **A `domainPredicate` costs more**, as it is checked at every point.
- **Grids cost the most.** Give a moving heatmap, contour or vector field a lower
  `resolution`.

## How fast it is

These are medians for a whole frame of a `Plot` of 800 × 600 with new parameters in
every frame, measured with `flutter test benchmark` on a computer. That is a debug
build, so an app that you release is several times faster. A screen with 60 frames a
second leaves 16.7 ms for each.

| What moves | Time for a frame |
|---|---:|
| One function | 8 ms |
| 24 parametric curves | 11 ms |
| A filled contour plot | 12 ms |
| Six kinds of series together, with a contour plot | 15 ms |

Moving the view is cheaper, as the curves are used again: about 5 ms for the 24
curves and 8 ms for the six kinds. A line of 100,000 points takes 6 ms, as what shares
half a pixel is drawn once.

`flutter test benchmark/series_benchmark_test.dart` measures every type of series on
your computer.

The **Animation Stress Test** in the example app has nine heavier scenes.
