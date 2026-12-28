import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

/// Three circles side by side, and nothing at the top.
List<PlotSeries> _circles() => [
  for (final (i, x) in const [-3.0, 0.0, 3.0].indexed)
    CircleSeries(
      center: PlotPoint.at(x, 0),
      radius: '1',
      filled: true,
      label: 'ABC'[i],
      id: i,
    ),
];

void main() {
  late PlotController controller;
  late ValueNotifier<List<PlotSeries>> shown;

  Future<void> show(
    WidgetTester tester, {
    bool several = true,
    Widget? beside,
  }) async {
    controller = PlotController();
    addTearDown(controller.dispose);
    shown = ValueNotifier(_circles());
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            ?beside,
            SizedBox(
              width: 700,
              height: 400,
              child: ValueListenableBuilder(
                valueListenable: shown,
                builder: (context, series, _) => Plot(
                  controller: controller,
                  spec: PlotSpec(series: series),
                  viewport: const ViewportSpec(
                    xMin: -7,
                    xMax: 7,
                    yMin: -4,
                    yMax: 4,
                  ),
                  interaction: PlotInteraction(enableMultiSelect: several),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Offset at(WidgetTester tester, double x, double y) =>
      tester.getTopLeft(find.byType(Plot)) +
      controller.worldToCanvas(Offset(x, y));

  Future<void> tap(
    WidgetTester tester,
    double x, {
    double y = 0,
    PointerDeviceKind kind = PointerDeviceKind.touch,
    LogicalKeyboardKey? key,
  }) async {
    if (key != null) await tester.sendKeyDownEvent(key);
    await tester.tapAt(at(tester, x, y), kind: kind);
    if (key != null) await tester.sendKeyUpEvent(key);
    // Longer than a double tap takes.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  List<Object?> selected() => [for (final s in controller.selectedSeries) s.id];

  const mouse = PointerDeviceKind.mouse;

  testWidgets('each tap of a finger adds one or takes it out', (tester) async {
    await show(tester);
    await tap(tester, -3);
    await tap(tester, 3);
    expect(selected(), [0, 2]);
    expect(controller.isSelected(shown.value[2]), isTrue);
    expect(controller.isSelected(shown.value[1]), isFalse);
    await tap(tester, -3);
    expect(selected(), [2]);
    await tap(tester, 0, y: 3.5);
    expect(selected(), isEmpty, reason: 'beside every series');
  });

  testWidgets('a click selects one, and with a key held down more', (
    tester,
  ) async {
    await show(tester);
    await tap(tester, -3, kind: mouse);
    await tap(tester, 0, kind: mouse);
    expect(selected(), [1]);
    for (final (key, x, expected) in [
      (LogicalKeyboardKey.shiftLeft, 3.0, [1, 2]),
      (LogicalKeyboardKey.controlLeft, -3.0, [1, 2, 0]),
      (LogicalKeyboardKey.metaLeft, 3.0, [1, 0]),
    ]) {
      await tap(tester, x, kind: mouse, key: key);
      expect(selected(), expected, reason: '${key.keyLabel} at $x');
    }
    // A click that misses keeps them only while a key is held.
    await tap(
      tester,
      0,
      y: 3.5,
      kind: mouse,
      key: LogicalKeyboardKey.shiftLeft,
    );
    expect(selected(), [1, 0]);
    await tap(tester, 0, y: 3.5, kind: mouse);
    expect(selected(), isEmpty);
  });

  testWidgets('without the setting there is one at a time', (tester) async {
    await show(tester, several: false);
    await tap(tester, -3);
    await tap(tester, 0);
    expect(selected(), [1]);
    await tap(tester, 3, kind: mouse, key: LogicalKeyboardKey.shiftLeft);
    expect(selected(), [2]);
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    expect(selected(), [0]);
  });

  testWidgets('the legend and the keyboard add and take out as well', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await show(tester);
    await tester.tap(find.text('A'), kind: mouse);
    await tester.tap(find.text('C'), kind: mouse);
    await tester.pumpAndSettle();
    expect(selected(), [0, 2]);
    expect(
      tester.getSemantics(find.text('A')),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(
      tester.getSemantics(find.text('B')),
      isSemantics(isSelected: false, isButton: true),
    );
    expect(find.semantics.byValue(RegExp('Selected 2 series: A, C')), findsOne);

    controller.requestKeyboardFocus();
    await tester.pump();
    // On from the plot, over the row of A, to the one of B.
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selected(), [0, 2, 1]);
    controller.requestKeyboardFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(selected(), isEmpty, reason: 'Esc lets go of all');
    handle.dispose();
  });

  testWidgets('two quick taps on two series select both', (tester) async {
    await show(tester);
    final before = controller.panZoom;
    await tester.tapAt(at(tester, -1, 0));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(at(tester, -2, 0));
    await tester.pumpAndSettle();
    expect(selected(), unorderedEquals([0, 1]));
    expect(controller.panZoom, before);
  });

  testWidgets('a double tap still resets the view', (tester) async {
    await show(tester);
    await tap(tester, -3);
    controller.zoomIn();
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(at(tester, 0, 0));
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pumpAndSettle();
    expect(controller.panZoom.zoom, 1);
    expect(selected(), [0], reason: 'as before the first of the two taps');
  });

  testWidgets('the others are dimmed, and come back with the last one', (
    tester,
  ) async {
    await show(tester);
    List<StaticPlotPainter> painters() => [
      for (final paint in tester.widgetList<CustomPaint>(
        find.byType(CustomPaint),
      ))
        if (paint.painter case final StaticPlotPainter painter) painter,
    ];
    controller.selectSeries([shown.value[0], shown.value[2]]);
    await tester.pumpAndSettle();
    expect(selected(), [0, 2]);
    expect(painters().first.selectedSeries, hasLength(2));
    expect(painters().first.nonSelectedAlpha, lessThan(0.2));
    controller.toggleSeries(shown.value[0]);
    await tester.pumpAndSettle();
    expect(painters().first.nonSelectedAlpha, lessThan(0.2));
    controller.toggleSeries(shown.value[2]);
    await tester.pumpAndSettle();
    expect(painters().first.nonSelectedAlpha, 1);
  });

  testWidgets('an app moves, copies and deletes what is selected', (
    tester,
  ) async {
    await show(
      tester,
      // Something that is built from the selection outside of the plot.
      beside: Builder(
        builder: (context) => ValueListenableBuilder(
          valueListenable: controller.signals.selectedSeries,
          builder: (context, selected, _) => Text('${selected.length} chosen'),
        ),
      ),
    );
    await tap(tester, -3);
    await tap(tester, 3);
    expect(find.text('2 chosen'), findsOne);

    const up = PlotTransform.translation(Offset(0, 1));
    shown.value = [
      for (final s in shown.value)
        controller.isSelected(s) ? s.transformedBy(up)! : s,
    ];
    await tester.pumpAndSettle();
    expect(selected(), [0, 2]);
    expect(controller.selectedSeries, [
      shown.value[0],
      shown.value[2],
    ], reason: 'where they are now');

    final copies = [
      for (final (i, s) in controller.selectedSeries.indexed)
        s.transformedBy(up, id: 10 + i)!,
    ];
    shown.value = [...shown.value, ...copies];
    controller.selectSeries(copies);
    await tester.pumpAndSettle();
    expect(selected(), [10, 11]);

    shown.value = [
      for (final s in shown.value)
        if (s.id != 10) s,
    ];
    await tester.pumpAndSettle();
    expect(selected(), [11]);
    expect(find.text('1 chosen'), findsOne);
    shown.value = shown.value.whereNot(controller.isSelected).toList();
    await tester.pumpAndSettle();
    expect(selected(), isEmpty);
    expect(find.text('0 chosen'), findsOne);
    expect(tester.takeException(), isNull);
  });
}

extension on List<PlotSeries> {
  Iterable<PlotSeries> whereNot(bool Function(PlotSeries) test) =>
      where((s) => !test(s));
}
