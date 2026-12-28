// PlotController.signals is valid from construction: a host can subscribe in
// initState, before any Plot exists, and keeps hearing the plot through
// attach, detach, re-attach and fullscreen. (Earlier it threw until the plot
// attached, which is what forced hosts to listen for attachment first.)

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

const _bounds = ViewportSpec(
  xMin: -10,
  xMax: 10,
  yMin: -10,
  yMax: 10,
  lockAspectRatio: false,
);

PlotSpec _spec() => PlotSpec(series: [FunctionSeries(expression: 'a * x + b')]);

Widget _host(Widget plot) => MaterialApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 800, height: 600, child: plot),
  ),
);

Plot _plot(PlotController controller) => Plot(
  spec: _spec(),
  viewport: _bounds,
  parameters: const PlotParameters({'a': 0.0, 'b': 0.0}),
  draggablePoints: const [DraggablePoint(xParam: 'a', yParam: 'b', radius: 10)],
  controller: controller,
);

void main() {
  testWidgets('a viewport listener added before the plot hears a drag', (
    tester,
  ) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    var heard = 0;
    // The host's initState: no plot, no attach dance, no StateError.
    controller.signals.panZoom.addListener(() => heard++);
    expect(controller.isAttached, isFalse);
    expect(controller.panZoom, const PanZoom());

    await tester.pumpWidget(_host(_plot(controller)));
    await tester.pumpAndSettle();
    expect(heard, 0);

    await tester.dragFrom(const Offset(100, 100), const Offset(80, 40));
    await tester.pumpAndSettle();
    expect(heard, greaterThan(0));
    expect(controller.panZoom.panX, isNot(0));
  });

  testWidgets('a parameters listener added before the plot hears a drag', (
    tester,
  ) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    final seen = <PlotParameters>[];
    controller.signals.parameters.addListener(
      () => seen.add(controller.signals.parameters.value),
    );

    await tester.pumpWidget(_host(_plot(controller)));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(400, 300), const Offset(40, -30));
    await tester.pumpAndSettle();

    expect(seen, isNotEmpty);
    expect(seen.last['a'], closeTo(1, 0.5));
    expect(seen.last['b'], closeTo(1, 0.5));
  });

  testWidgets('pointer and cursor signals follow the plot', (tester) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    final pointer = <Offset?>[];
    controller.signals.pointer.addListener(
      () => pointer.add(controller.signals.pointer.value),
    );

    await tester.pumpWidget(_host(_plot(controller)));
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(const Offset(300, 200));
    await tester.pump();
    expect(pointer.last, const Offset(300, 200));
  });

  testWidgets('signals keep one identity and rest while no plot is mounted', (
    tester,
  ) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    final signals = controller.signals;

    await tester.pumpWidget(_host(_plot(controller)));
    await tester.pumpAndSettle();
    expect(controller.isAttached, isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(controller.isAttached, isFalse);
    expect(controller.signals, same(signals));
    expect(signals.cursor.value, SystemMouseCursors.basic);
    expect(signals.pointer.value, isNull);

    await tester.pumpWidget(_host(_plot(controller)));
    await tester.pumpAndSettle();
    expect(controller.isAttached, isTrue);
    expect(controller.signals, same(signals));
    expect(tester.takeException(), isNull);
  });

  testWidgets('listeners keep working through the fullscreen hand-off', (
    tester,
  ) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    var heard = 0;
    controller.signals.panZoom.addListener(() => heard++);

    await tester.pumpWidget(_host(_plot(controller)));
    await tester.pumpAndSettle();
    controller.toggleFullscreen();
    await tester.pumpAndSettle();

    final before = heard;
    controller.zoomIn();
    await tester.pumpAndSettle();
    expect(heard, greaterThan(before), reason: 'the fullscreen plot is heard');

    controller.toggleFullscreen();
    await tester.pumpAndSettle();
    final afterReturn = heard;
    controller.zoomOut();
    await tester.pumpAndSettle();
    expect(heard, greaterThan(afterReturn), reason: 'and so is the outer plot');
  });
}
