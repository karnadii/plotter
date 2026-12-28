import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

const _view = ViewportSpec(xMin: -5, xMax: 5, yMin: -5, yMax: 5);

/// A 400 x 400 plot of -5 to 5 with lines at whole numbers.
Future<PlotController> _pump(
  WidgetTester tester, {
  PlotTool? tool,
  List<PlotSeries> series = const [],
  PlotInteraction? interaction,
  List<DraggablePoint> draggablePoints = const [],
  PlotParameters parameters = PlotParameters.empty,
}) async {
  final controller = PlotController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: SizedBox(
          width: 400,
          height: 400,
          child: Plot(
            controller: controller,
            spec: PlotSpec(series: series),
            viewport: _view,
            interaction: interaction,
            xAxis: const AxisStyle(step: 1),
            yAxis: const AxisStyle(step: 1),
            tool: tool,
            draggablePoints: draggablePoints,
            parameters: parameters,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

extension on WidgetTester {
  /// Where the data point [world] is on the screen.
  Offset at(PlotController controller, Offset world) =>
      getTopLeft(find.byType(Plot)) + controller.worldToCanvas(world);
}

Matcher _near(Offset expected, [double distance = 0.05]) => predicate<Offset>(
  (p) => (p - expected).distance < distance,
  'is close to $expected',
);

void main() {
  group('a tool', () {
    testWidgets('gets a drag from where the finger went down', (tester) async {
      final seen = <String, List<PlotPointer>>{};
      void note(String name, PlotPointer p) => (seen[name] ??= []).add(p);
      final controller = await _pump(
        tester,
        tool: PlotTool(
          onDragStart: (p) {
            note('start', p);
            return true;
          },
          onDragUpdate: (p) => note('update', p),
          onDragEnd: (p) => note('end', p),
        ),
      );
      await tester.timedDragFrom(
        tester.at(controller, const Offset(-3.1, 2.1)),
        tester.at(controller, const Offset(1.1, -0.9)) -
            tester.at(controller, const Offset(-3.1, 2.1)),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();

      expect(seen['start'], hasLength(1));
      expect(seen['start']!.single.world, _near(const Offset(-3.1, 2.1)));
      expect(seen['start']!.single.snapped, const Offset(-3, 2));
      expect(seen['update'], isNotEmpty);
      expect(seen['end'], hasLength(1));
      expect(seen['end']!.single.world, _near(const Offset(1.1, -0.9)));
      expect(seen['end']!.single.snapped, const Offset(1, -1));
      expect(controller.panZoom, const PanZoom(), reason: 'the view stayed');
      expect(controller.canUndo, isFalse);
    });

    testWidgets('leaves a drag that it does not take to the plot', (
      tester,
    ) async {
      var updates = 0;
      final controller = await _pump(
        tester,
        tool: PlotTool(
          onDragStart: (p) => p.hit != null,
          onDragUpdate: (_) => updates++,
        ),
      );
      await tester.dragFrom(
        tester.at(controller, Offset.zero),
        const Offset(80, 0),
      );
      await tester.pumpAndSettle();
      expect(updates, 0);
      expect(controller.panZoom.panX, isNot(0));
    });

    testWidgets('lets two fingers zoom', (tester) async {
      var ends = 0;
      final controller = await _pump(
        tester,
        tool: PlotTool(onDragStart: (_) => true, onDragEnd: (_) => ends++),
      );
      final center = tester.at(controller, Offset.zero);
      final first = await tester.startGesture(center - const Offset(30, 0));
      await first.moveBy(const Offset(-30, 0));
      await first.moveBy(const Offset(-10, 0));
      final second = await tester.startGesture(center + const Offset(30, 0));
      for (var i = 0; i < 5; i++) {
        await first.moveBy(const Offset(-10, 0));
        await second.moveBy(const Offset(10, 0));
        await tester.pump();
      }
      expect(ends, 1, reason: 'the second finger ends the drag');
      expect(controller.panZoom.zoom, greaterThan(1.1));
      await first.up();
      await second.up();
      await tester.pumpAndSettle();
    });

    testWidgets('comes after the handles of draggable points', (tester) async {
      var starts = 0;
      final controller = await _pump(
        tester,
        tool: PlotTool(
          onDragStart: (_) {
            starts++;
            return true;
          },
        ),
        draggablePoints: const [DraggablePoint(xParam: 'a', yParam: 'b')],
        parameters: const PlotParameters({'a': 1, 'b': 1}),
      );
      await tester.dragFrom(
        tester.at(controller, const Offset(1, 1)),
        const Offset(80, 0),
      );
      await tester.pumpAndSettle();
      expect(starts, 0);
      expect(controller.parameters['a'], greaterThan(2));
    });

    testWidgets('keeps the taps that it wants', (tester) async {
      final circle = CircleSeries(center: PlotPoint.zero, radius: '2');
      final taps = <PlotPointer>[];
      final controller = await _pump(
        tester,
        series: [circle],
        tool: PlotTool(
          onTap: (p) {
            taps.add(p);
            return p.hit == null;
          },
        ),
      );
      await tester.tapAt(tester.at(controller, const Offset(-3.9, -4.1)));
      await tester.pumpAndSettle();
      expect(taps.single.hit, isNull);
      expect(taps.single.snapped, const Offset(-4, -4));
      expect(controller.selectedSeries, isEmpty);

      await tester.tapAt(tester.at(controller, const Offset(2.05, 0)));
      await tester.pumpAndSettle();
      expect(taps.last.hit?.series, circle);
      expect(controller.selectedSeries, [circle], reason: 'left to the plot');
    });

    testWidgets('works on a plot that does not move', (tester) async {
      final starts = <Offset>[];
      final controller = await _pump(
        tester,
        interaction: PlotInteraction.none,
        tool: PlotTool(
          onDragStart: (p) {
            starts.add(p.snapped);
            return true;
          },
        ),
      );
      await tester.dragFrom(
        tester.at(controller, const Offset(1, 2)),
        const Offset(60, 60),
      );
      await tester.pumpAndSettle();
      expect(starts, [const Offset(1, 2)]);
    });

    testWidgets('can change the cursor', (tester) async {
      Future<MouseCursor?> cursorWith(PlotTool? tool) async {
        await _pump(tester, tool: tool);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(
          location: tester.getCenter(find.byType(Plot)) + const Offset(-40, 60),
        );
        await tester.pumpAndSettle();
        final cursor = RendererBinding.instance.mouseTracker
            .debugDeviceActiveCursor(1);
        await mouse.removePointer();
        return cursor;
      }

      expect(
        await cursorWith(const PlotTool(cursor: SystemMouseCursors.precise)),
        SystemMouseCursors.precise,
      );
      expect(await cursorWith(null), isNot(SystemMouseCursors.precise));
    });
  });

  group('the controller', () {
    testWidgets('goes from the data to the canvas and back', (tester) async {
      final controller = await _pump(tester);
      const world = Offset(1.5, -2.25);
      final canvas = controller.worldToCanvas(world);
      expect(controller.canvasToWorld(canvas), _near(world, 1e-9));
      expect(
        controller.worldToCanvas(const Offset(2.5, -2.25)).dx,
        greaterThan(canvas.dx),
      );
      expect(
        controller.worldToCanvas(const Offset(1.5, 0)).dy,
        lessThan(canvas.dy),
      );
      // It follows the view.
      controller.animatePanZoom(const PanZoom(zoom: 2));
      await tester.pumpAndSettle();
      expect(controller.worldToCanvas(world), isNot(_near(canvas)));
      expect(
        controller.canvasToWorld(controller.worldToCanvas(world)),
        _near(world, 1e-9),
      );
      expect(
        controller.snapToGrid(const Offset(1.4, -2.4)),
        const Offset(1, -2),
      );
    });

    testWidgets('finds the series at a position', (tester) async {
      final circle = CircleSeries(
        center: PlotPoint.zero,
        radius: '3',
        filled: true,
      );
      final small = RectangleSeries(
        center: PlotPoint.zero,
        width: '1',
        height: '1',
        filled: true,
      );
      final hidden = circle.copyWith(visible: false, id: 'hidden');
      final line = LineSeries(
        point1: const PlotPoint.at(-5, 4),
        point2: const PlotPoint.at(5, 4),
      );
      final controller = await _pump(
        tester,
        series: [circle, small, hidden, line],
      );
      PlotSeries? at(Offset world) =>
          controller.hitTest(controller.worldToCanvas(world))?.series;
      expect(at(const Offset(1.8, 0)), circle, reason: 'inside');
      expect(at(const Offset(3.1, 0)), circle, reason: 'next to its line');
      expect(at(const Offset(0.1, 0.1)), small, reason: 'on top');
      expect(at(const Offset(2, 4.1)), line);
      expect(at(const Offset(4.5, -4)), isNull);
      expect(
        controller
            .hitTest(
              controller.worldToCanvas(const Offset(4.5, 0)),
              radius: 100,
            )
            ?.series,
        circle,
      );
    });

    testWidgets('finds the series inside a box', (tester) async {
      final point = PointSeries(position: const PlotPoint.at(1, 1));
      final circle = CircleSeries(center: PlotPoint.zero, radius: '2');
      final line = LineSeries(
        point1: PlotPoint.zero,
        point2: const PlotPoint.at(1, 1),
      );
      final curve = FunctionSeries(expression: 'x');
      final controller = await _pump(
        tester,
        series: [point, circle, line, curve],
      );
      List<PlotSeries> within(double size) => controller.hitTestRect(
        Rect.fromPoints(
          controller.worldToCanvas(Offset(-size, -size)),
          controller.worldToCanvas(Offset(size, size)),
        ),
      );
      expect(within(1.5), [point]);
      expect(within(2.5), [point, circle]);
      expect(within(20), [point, circle], reason: 'lines never end');
    });

    test('says so when there is no plot', () {
      final controller = PlotController();
      addTearDown(controller.dispose);
      expect(() => controller.worldToCanvas(Offset.zero), throwsStateError);
      expect(() => controller.hitTest(Offset.zero), throwsStateError);
    });
  });

  testWidgets('a tap inside a filled shape selects it', (tester) async {
    final circle = CircleSeries(
      center: PlotPoint.zero,
      radius: '3',
      filled: true,
    );
    final controller = await _pump(tester, series: [circle]);
    await tester.tapAt(tester.at(controller, const Offset(0.4, -0.6)));
    await tester.pumpAndSettle();
    expect(controller.selectedSeries, [circle]);
  });

  testWidgets('a tool draws a box that selects what is inside', (tester) async {
    // The recipe of doc/interactivity.md.
    final controller = PlotController();
    addTearDown(controller.dispose);
    final box = ValueNotifier<RectangleSeries?>(null);
    addTearDown(box.dispose);
    final circles = [
      for (final x in const [-3.0, 0.0, 3.0])
        CircleSeries(center: PlotPoint.at(x, 0), radius: '1', id: x),
    ];
    late PlotPointer from;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 400,
            child: ValueListenableBuilder(
              valueListenable: box,
              builder: (context, shown, _) => Plot(
                controller: controller,
                spec: PlotSpec(series: [...circles, ?shown]),
                viewport: _view,
                interaction: const PlotInteraction(enableMultiSelect: true),
                tool: PlotTool(
                  onDragStart: (pointer) {
                    from = pointer;
                    return true;
                  },
                  onDragUpdate: (pointer) {
                    final area = Rect.fromPoints(from.world, pointer.world);
                    box.value = RectangleSeries(
                      center: PlotPoint.fromOffset(area.center),
                      width: '${area.width}',
                      height: '${area.height}',
                      id: 'box',
                    );
                  },
                  onDragEnd: (pointer) {
                    final inside = controller.hitTestRect(
                      Rect.fromPoints(from.canvas, pointer.canvas),
                    );
                    controller.selectSeries(inside.where((s) => s.id != 'box'));
                    box.value = null;
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final start = tester.at(controller, const Offset(-4.5, 1.5));
    await tester.timedDragFrom(
      start,
      tester.at(controller, const Offset(1.5, -1.5)) - start,
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    expect(controller.selectedSeries, circles.take(2));
    expect(tester.takeException(), isNull);
  });
}
