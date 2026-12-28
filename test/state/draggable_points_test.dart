import 'package:flutter/foundation.dart'
    show SynchronousFuture, ValueListenable;
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerHoverEvent;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/state/viewport_manager.dart';

void main() {
  group('Draggable Point Parameters Tests', () {
    testWidgets('Tapping and dragging a point triggers onParametersChanged', (
      tester,
    ) async {
      PlotParameters? updatedParams;

      final parameters = const PlotParameters({'a': 0.0, 'b': 0.0});

      final controller = PlotController();
      // The listener is added after pumpWidget below only to mirror the
      // original flow; signals are valid before the plot exists.

      final draggablePoint = const DraggablePoint(
        xParam: 'a',
        yParam: 'b',
        radius: 10.0,
      );

      final widget = Plot(
        spec: PlotSpec(series: [FunctionSeries(expression: 'a * x + b')]),
        viewport: const vp.ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        parameters: parameters,
        draggablePoints: [draggablePoint],
        controller: controller,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 800, height: 600, child: widget),
          ),
        ),
      );
      controller.signals.parameters.addListener(() {
        updatedParams = controller.parameters;
      });

      await tester.pumpAndSettle();

      // Mapped center of the 800x600 canvas is (400, 300)
      final center = const Offset(400, 300);

      // Drag from (400, 300) by delta (40, -30)
      await tester.dragFrom(center, const Offset(40, -30));
      await tester.pump();

      expect(updatedParams, isNotNull);
      final aVal = updatedParams!['a'];
      final bVal = updatedParams!['b'];

      expect(aVal, closeTo(1.0, 0.05));
      expect(bVal, closeTo(1.0, 0.05));

      // Settle any pending double-tap recognizer timers
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
    });

    testWidgets('fixedToGrid capture quantizes dragged parameters', (
      tester,
    ) async {
      PlotParameters? updated;
      final controller = PlotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 800,
              height: 600,
              child: Plot(
                spec: PlotSpec(
                  series: [FunctionSeries(expression: 'a * x + b')],
                ),
                viewport: const vp.ViewportSpec(
                  xMin: -10,
                  xMax: 10,
                  yMin: -10,
                  yMax: 10,
                  lockAspectRatio: false,
                ),
                parameters: const PlotParameters({'a': 0.0, 'b': 0.0}),
                draggablePoints: const [
                  DraggablePoint(
                    xParam: 'a',
                    yParam: 'b',
                    snapMode: DragSnapMode.lockToGrid,
                  ),
                ],
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.signals.parameters.addListener(() {
        updated = controller.parameters;
      });

      await tester.dragFrom(const Offset(400, 300), const Offset(140, -105));
      await tester.pump();

      expect(updated, isNotNull);
      // The grid step comes from the 1/2/5 ladder, so captured world
      // coordinates are always integers regardless of the chosen step.
      for (final key in ['a', 'b']) {
        final value = updated![key] as double;
        expect(value, closeTo(value.roundToDouble(), 1e-9));
      }
      expect(updated!['a'], isNot(0.0));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
    });

    testWidgets(
      'Dragging a point triggers a re-sample with the new parameters',
      (tester) async {
        // The `parameters` on the Plot widget are a const; on
        // `onParametersChanged`, the host must rebuild with the new
        // value. A real parent does this in setState. This test
        // exercises the round trip end to end: drag → callback →
        // setState → rebuild → re-sample with new parameter values.
        final tracking = _TrackingSampler();
        final hostKey = GlobalKey<_DraggableHostState>();

        await tester.pumpWidget(
          MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 800,
                height: 600,
                child: _DraggableHost(key: hostKey, sampler: tracking),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final initialCount = tracking.requests.length;
        expect(initialCount, greaterThan(0));

        await tester.dragFrom(const Offset(400, 300), const Offset(40, -30));
        await tester.pump();
        await tester.pumpAndSettle(const Duration(milliseconds: 500));

        final host = hostKey.currentState!;
        expect(host.lastA, isNotNull, reason: 'host should see parameter a');
        expect(host.lastB, isNotNull, reason: 'host should see parameter b');

        expect(
          tracking.requests.length,
          greaterThan(initialCount),
          reason: 'drag should trigger at least one re-sample',
        );
        final lastRequest = tracking.requests.last;
        final a = lastRequest.parameters.values['a'];
        final b = lastRequest.parameters.values['b'];
        expect(a, isNotNull, reason: 'sampler must receive parameter a');
        expect(b, isNotNull, reason: 'sampler must receive parameter b');
        // The sampler's last request must match the host's last seen
        // values — the end-to-end round trip is what we're testing.
        expect(a!, closeTo(host.lastA!, 0.0001));
        expect(b!, closeTo(host.lastB!, 0.0001));
      },
    );

    testWidgets(
      'crosshair tracks the cursor while a draggable point is being dragged',
      (tester) async {
        // The implicit-interactive example relies on the crosshair
        // staying glued to the cursor during a drag, so the user can
        // see the (x, y) they're moving the handle to in real time.
        // Before the fix, the drag branch of onScaleUpdate returned
        // early and left the crosshair's mouse position at the
        // gesture start.
        final stateKey = GlobalKey();
        final dragObserved = <Offset?>[];

        await tester.pumpWidget(
          MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 800,
                height: 600,
                child: _DraggableHost(
                  key: stateKey,
                  sampler: _TrackingSampler(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final handler = (stateKey.currentState as _DraggableHostState)
            .controller
            .plotState
            ?.interactionHandler;
        expect(handler, isNotNull);

        // Drive a synthetic drag with startGesture so we can read
        // the crosshair mid-gesture, before onGestureEnd clears it.
        final gesture = await tester.startGesture(const Offset(400, 300));
        await tester.pump();

        // First move: halfway through the planned delta.
        await gesture.moveBy(const Offset(20, -15));
        await tester.pump();
        dragObserved.add(handler!.mousePosition);

        // Second move: full delta.
        await gesture.moveBy(const Offset(20, -15));
        await tester.pump();
        dragObserved.add(handler.mousePosition);

        await gesture.up();
        await tester.pump();

        // Filter out the post-gesture null (onGestureEnd clears the
        // crosshair when the pointer lifts).
        final nonNull = dragObserved.whereType<Offset>().toList();
        expect(
          nonNull,
          isNotEmpty,
          reason:
              'handler should have observed crosshair positions during drag',
        );
        // The last observed position should be near the end of the
        // drag delta (400 + 40, 300 - 30) — within a few pixels.
        final last = nonNull.last;
        expect(last.dx, closeTo(440, 5));
        expect(last.dy, closeTo(270, 5));

        await tester.pumpAndSettle(const Duration(milliseconds: 500));
      },
    );

    testWidgets(
      'mouse hover-then-drag moves handle even when overlapping curves, vertices, and POIs',
      (tester) async {
        final controller = PlotController();
        addTearDown(controller.dispose);

        var params = const PlotParameters({
          'a': 0.0,
          'b': 0.0,
          'c': 4.0,
          'd': 0.0,
          'e': 2.0,
          'f': 4.0,
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 800,
                height: 600,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return Plot(
                      spec: PlotSpec(
                        series: [
                          PolygonSeries(
                            id: 'triangle',
                            vertices: [
                              PlotPoint('a', 'b'),
                              PlotPoint('c', 'd'),
                              PlotPoint('e', 'f'),
                            ],
                          ),
                          CircleSeries(
                            id: 'circle',
                            center: PlotPoint('a', 'b'),
                            radius: '4',
                          ),
                          LineSeries(
                            id: 'line',
                            point1: PlotPoint('a', 'b'),
                            point2: PlotPoint('e', 'f'),
                          ),
                          FunctionSeries(expression: 'x'),
                        ],
                      ),
                      viewport: const vp.ViewportSpec(
                        xMin: -10,
                        xMax: 10,
                        yMin: -10,
                        yMax: 10,
                        lockAspectRatio: false,
                      ),
                      interaction: const PlotInteraction(
                        enableSnapToCurve: true,
                        poiVisibility: PoiVisibility.always,
                      ),
                      parameters: params,
                      draggablePoints: const [
                        DraggablePoint(xParam: 'a', yParam: 'b', radius: 9),
                      ],
                      controller: controller,
                    );
                  },
                ),
              ),
            ),
          ),
        );

        controller.signals.parameters.addListener(() {
          params = controller.parameters;
        });

        await tester.pumpAndSettle();

        const handlePos = Offset(400, 300);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);

        await mouse.addPointer(location: const Offset(100, 100));
        await tester.pump();
        await mouse.moveTo(handlePos);
        await tester.pump();

        expect(controller.cursorSnap, isNull);
        await mouse.down(handlePos);
        await tester.pump();
        await mouse.moveBy(const Offset(80, -60));
        await tester.pump();
        await mouse.up();
        await tester.pumpAndSettle();

        expect(params['a'], closeTo(2.0, 0.25));
        expect(params['b'], closeTo(2.0, 0.25));
      },
    );

    test('InteractionHandler prioritizes draggable handles over snap/slop and picks closest handle', () {
      const size = Size(800, 600);
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        interaction: const PlotInteraction(enableSnapToCurve: true),
        theme: const PlotTheme(padding: EdgeInsets.zero),
      );
      final vm = ViewportManager(config: config);
      addTearDown(vm.dispose);
      final handler = InteractionHandler.local(vm);
      addTearDown(handler.dispose);

      final line = FunctionSeries(expression: 'x');
      final frame = PlotFrame(
        revision: 1,
        series: [
          SampledCurveSeries(
            line,
            SampledCurve(
              const [
                SampledPoint(x: -5, y: -5, valid: true),
                SampledPoint(x: 0, y: 0, valid: true),
                SampledPoint(x: 5, y: 5, valid: true),
              ],
              const [0],
            ),
          ),
        ],
      );
      final points = const [
        DraggablePoint(xParam: 'ax', yParam: 'ay', radius: 9),
        DraggablePoint(xParam: 'bx', yParam: 'by', radius: 9),
      ];
      final params = const PlotParameters({
        'ax': 0.0,
        'ay': 0.0,
        'bx': 0.25, // x = 410 px on 800px [-10, 10]
        'by': 0.0,
      });

      // Pre-populate snap right on top of handle A at (400, 300).
      handler.onHover(
        const PointerHoverEvent(position: Offset(400, 300)),
        size,
        frame,
      );
      expect(handler.snapResult, isNotNull);

      // Mouse down near (400, 300) should capture handle A rather than snap,
      // and fast pointer slop past tolerance before onScaleStart must still drag A.
      handler.onPointerDown(
        const PointerDownEvent(position: Offset(400, 300)),
        size,
        frame,
        draggablePoints: points,
        parameters: params,
      );
      expect(handler.isDraggingSnap, isFalse);

      handler.onScaleStart(
        ScaleStartDetails(focalPoint: const Offset(430, 300), pointerCount: 1),
        size,
        draggablePoints: points,
        parameters: params,
        frame: frame,
      );
      expect(handler.isDraggingSnap, isFalse);

      handler.onScaleUpdate(
        ScaleUpdateDetails(focalPoint: const Offset(440, 270)),
        size,
        frame,
        draggablePoints: points,
        parameters: params,
      );
      final updatedA = handler.parametersSignal.value;
      expect(updatedA['ax'], closeTo(1.0, 1e-6));
      expect(updatedA['bx'], closeTo(0.25, 1e-6));
      handler.onScaleEnd();

      // Overlapping handles: clicking at (412, 300) is closer to B (410) than A (400).
      handler.onPointerDown(
        const PointerDownEvent(position: Offset(412, 300)),
        size,
        frame,
        draggablePoints: points,
        parameters: params,
      );
      handler.onScaleStart(
        ScaleStartDetails(focalPoint: const Offset(412, 300), pointerCount: 1),
        size,
        draggablePoints: points,
        parameters: params,
        frame: frame,
      );
      handler.onScaleUpdate(
        ScaleUpdateDetails(focalPoint: const Offset(440, 300)),
        size,
        frame,
        draggablePoints: points,
        parameters: params,
      );
      final updatedB = handler.parametersSignal.value;
      expect(updatedB['bx'], closeTo(1.0, 1e-6));
      expect(updatedB['ax'], closeTo(0.0, 1e-6));
      handler.onScaleEnd();
    });

    testWidgets(
      'DraggablePoint.label supports custom display labels, copyWith clearLabel, and Equatable',
      (tester) async {
        const plain = DraggablePoint(xParam: 'ax', yParam: 'ay');
        expect(plain.label, isNull);

        const labelled = DraggablePoint(xParam: 'ax', yParam: 'ay', label: 'A');
        expect(labelled.label, 'A');
        expect(plain.copyWith(label: 'A'), labelled);
        expect(labelled.copyWith(clearLabel: true), plain);
        expect(labelled, isNot(plain));

        await tester.pumpWidget(
          MaterialApp(
            home: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [FunctionSeries(expression: 'ax * x + ay')],
                ),
                parameters: const PlotParameters({
                  'ax': 1.0,
                  'ay': 2.0,
                  'bx': -1.0,
                  'by': 0.0,
                }),
                draggablePoints: const [
                  DraggablePoint(xParam: 'ax', yParam: 'ay', label: 'A'),
                  DraggablePoint(xParam: 'bx', yParam: 'by', label: ''),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}

/// Mirrors how a real consumer would integrate `Plot` with draggable
/// parameters: holds the parameters in state, rebuilds the widget
/// when the callback fires, and records the last values seen.
class _DraggableHost extends StatefulWidget {
  const _DraggableHost({super.key, required this.sampler});
  final PlotSampler sampler;

  @override
  State<_DraggableHost> createState() => _DraggableHostState();
}

class _DraggableHostState extends State<_DraggableHost> {
  final PlotController _controller = PlotController();
  PlotParameters _parameters = const PlotParameters({'a': 0.0, 'b': 0.0});
  double? lastA;
  double? lastB;

  PlotController get controller => _controller;

  @override
  void initState() {
    super.initState();
    // Deliberately keeps the old "wait for attach" subscription: it must
    // still work now that `signals` is valid from construction.
    _controller.addListener(_onControllerChanged);
    _maybeSubscribe();
  }

  void _onControllerChanged() => _maybeSubscribe();

  ValueListenable<PlotParameters>? _paramsSignal;
  void _maybeSubscribe() {
    if (_paramsSignal != null) return;
    if (!_controller.isAttached) return;
    _paramsSignal = _controller.signals.parameters;
    _paramsSignal!.addListener(_onParamsChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _paramsSignal?.removeListener(_onParamsChanged);
    super.dispose();
  }

  void _onParamsChanged() {
    setState(() {
      _parameters = _controller.parameters;
      lastA = _parameters['a'];
      lastB = _parameters['b'];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Plot(
      spec: PlotSpec(series: [FunctionSeries(expression: 'a * x + b')]),
      viewport: const vp.ViewportSpec(
        xMin: -10,
        xMax: 10,
        yMin: -10,
        yMax: 10,
        lockAspectRatio: false,
      ),
      parameters: _parameters,
      draggablePoints: const [
        DraggablePoint(xParam: 'a', yParam: 'b', radius: 10.0),
      ],
      sampler: widget.sampler,
      controller: _controller,
    );
  }
}

/// Records every [PlotSampleRequest] it receives.
class _TrackingSampler implements PlotSampler {
  final List<PlotSampleRequest> requests = [];

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    requests.add(request);
    return SynchronousFuture<PlotFrame>(
      PlotFrame(revision: request.revision, series: const []),
    );
  }
}
