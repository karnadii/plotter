import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/movable_handle.dart';
import 'package:plotter/src/widgets/overlays/help_overlay.dart';

Finder findTooltip(Pattern message) => find.byWidgetPredicate((widget) {
  if (widget is! Tooltip) return false;
  final text = widget.message ?? widget.richMessage?.toPlainText() ?? '';
  return message is RegExp ? message.hasMatch(text) : text == message;
});

const _view = ViewportSpec(
  xMin: -10,
  xMax: 10,
  yMin: -10,
  yMax: 10,
  lockAspectRatio: false,
);

void main() {
  late PlotController controller;
  setUp(() => controller = PlotController());
  tearDown(() => controller.dispose());

  /// A plot whose app feeds the parameters back, as the guide says.
  Future<void> show(
    WidgetTester tester, {
    List<PlotSeries>? series,
    List<DraggablePoint> points = const [],
    Map<String, double> parameters = const {},
    ScaleSpec? scale,
    ViewportSpec viewport = _view,
    void Function(ImageSeries, Offset)? onImage,
    PlotTheme? theme,
  }) async {
    var values = PlotParameters(parameters);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 600,
              height: 500,
              child: StatefulBuilder(
                builder: (context, setState) {
                  controller.signals.parameters.addListener(() {
                    if (controller.parameters != values && context.mounted) {
                      setState(() => values = controller.parameters);
                    }
                  });
                  return Plot(
                    controller: controller,
                    viewport: viewport,
                    scale: scale,
                    theme: theme,
                    parameters: values,
                    draggablePoints: points,
                    onImagePositionChanged: onImage,
                    spec: PlotSpec(
                      series:
                          series ??
                          [
                            FunctionSeries(
                              expression: 'x^2 - 4',
                              id: 'f',
                              label: 'parabola',
                            ),
                            FunctionSeries(expression: 'x', label: 'line'),
                          ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  /// What the keyboard is on, in the words of a screen reader.
  String focused() {
    final nodes = find.semantics
        .byPredicate(
          (node) =>
              node
                  .getSemanticsData()
                  .flagsCollection
                  .isFocused
                  .toBoolOrNull() ??
              false,
        )
        .evaluate();
    return nodes.isEmpty ? '' : nodes.single.label;
  }

  testWidgets('Tab goes to the plot, its legend and its buttons', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      points: const [DraggablePoint(xParam: 'a', yParam: 'b', label: 'A')],
      parameters: {'a': 1, 'b': 2},
    );
    final visited = <String>{};
    for (var i = 0; i < 9; i++) {
      await press(tester, LogicalKeyboardKey.tab);
      visited.add(focused());
    }
    // The view is where it started, so there is nothing to reset yet.
    expect(visited, {
      'Plot',
      'A',
      'parabola',
      'line',
      'Zoom In',
      'Zoom Out',
      'Fit to Data',
      'Fullscreen',
      'Help',
    });
    // The rows of the legend come one after the other, and so do the buttons.
    final order = visited.toList();
    expect(order.indexOf('line') - order.indexOf('parabola'), 1);
    expect(order.indexOf('Help') - order.indexOf('Zoom In'), 4);
    handle.dispose();
  });

  testWidgets('Enter and Space press what the keyboard is on', (tester) async {
    final handle = tester.ensureSemantics();
    await show(tester);
    Future<void> goTo(String label) async {
      for (var i = 0; i < 12 && focused() != label; i++) {
        await press(tester, LogicalKeyboardKey.tab);
      }
      expect(focused(), label);
    }

    await goTo('line');
    await press(tester, LogicalKeyboardKey.enter);
    expect(controller.selectedSeries.single.label, 'line');
    await press(tester, LogicalKeyboardKey.space);
    expect(controller.selectedSeries, isEmpty);

    await goTo('Zoom In');
    await press(tester, LogicalKeyboardKey.space);
    expect(controller.panZoom.zoom, greaterThan(1));
    // The keys of the plot work from its buttons as well.
    final before = controller.panZoom;
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.panZoom.panX, isNot(before.panX));
    handle.dispose();
  });

  testWidgets('a ring shows where the keyboard is, but not after a click', (
    tester,
  ) async {
    await show(tester);
    expect(find.byType(FocusRing), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(find.byType(FocusRing), findsOneWidget);
    expect(
      tester.getSize(find.byType(FocusRing)),
      tester.getSize(find.byType(Plot)),
    );

    await tester.tapAt(tester.getCenter(find.byType(Plot)));
    await tester.pumpAndSettle();
    expect(find.byType(FocusRing), findsNothing);
    // It still has the keyboard.
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.panZoom.panX, isNot(0));
  });

  group('the help', () {
    testWidgets('keeps the keyboard until it closes', (tester) async {
      final handle = tester.ensureSemantics();
      await show(tester);
      await press(tester, LogicalKeyboardKey.tab);
      expect(focused(), 'Plot');
      controller.setHelpOverlayVisible(true);
      await tester.pumpAndSettle();
      expect(focused(), 'Close');
      for (var i = 0; i < 3; i++) {
        await press(tester, LogicalKeyboardKey.tab);
        expect(focused(), 'Close', reason: 'the only button in the dialog');
      }

      final before = controller.panZoom;
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.numpadAdd);
      expect(controller.panZoom, before, reason: 'the plot is behind it');

      await press(tester, LogicalKeyboardKey.escape);
      expect(find.byType(HelpOverlay), findsNothing);
      expect(focused(), 'Plot', reason: 'back to where it was');
      handle.dispose();
    });

    testWidgets('closes with Enter on its button', (tester) async {
      await show(tester);
      controller.setHelpOverlayVisible(true);
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.byType(HelpOverlay), findsNothing);
    });
  });

  testWidgets('Esc lets go of the selection, then leaves the fullscreen page', (
    tester,
  ) async {
    await show(tester);
    final plot = tester.widget<Plot>(find.byType(Plot));
    controller.selectSeries([plot.spec.series.first]);
    controller.requestKeyboardFocus();
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.bracketRight);
    expect(controller.activePoi, isNotNull);
    await press(tester, LogicalKeyboardKey.escape);
    expect(controller.activePoi, isNull);
    expect(controller.selectedSeries, isEmpty);

    controller.toggleFullscreen();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
    // The page takes the keys without a click.
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byIcon(Icons.fullscreen_exit), findsNothing);
  });

  testWidgets('Esc goes on to the app when nothing is open', (tester) async {
    var escapes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () => escapes++,
          },
          child: Plot(
            controller: controller,
            interaction: const PlotInteraction(autofocus: true),
            spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.escape);
    expect(escapes, 1);
  });

  group('the arrow keys move a point', () {
    Future<void> showPoint(
      WidgetTester tester,
      DraggablePoint point, {
      required Offset at,
      List<PlotSeries>? series,
      ScaleSpec? scale,
      ViewportSpec viewport = _view,
    }) async {
      await show(
        tester,
        points: [point],
        parameters: {'a': at.dx, 'b': at.dy},
        series: series ?? [],
        scale: scale,
        viewport: viewport,
        theme: const PlotTheme(legend: LegendStyle.hidden),
      );
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.tab);
    }

    Offset place() {
      final values = controller.parameters.values;
      return Offset(values['a']!, values['b']!);
    }

    // The lines of the grid are 5 apart.
    testWidgets('to round numbers, and by a tenth with Shift', (tester) async {
      await showPoint(
        tester,
        const DraggablePoint(xParam: 'a', yParam: 'b'),
        at: const Offset(1.234, 2),
      );
      final view = controller.panZoom;
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(place(), const Offset(1.5, 2));
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(place(), const Offset(2, 2));
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(place(), const Offset(2, 2.5));
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(place(), const Offset(2, 1.5));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(place(), const Offset(1.95, 1.5));
      expect(controller.panZoom, view, reason: 'the view stays');
    });

    testWidgets('only the way it can go', (tester) async {
      await showPoint(
        tester,
        const DraggablePoint(
          xParam: 'a',
          yParam: 'b',
          dragMode: DragMode.horizontal,
        ),
        at: const Offset(1, 2),
      );
      final view = controller.panZoom;
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(controller.panZoom, view);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(place(), const Offset(0.5, 2));
    });

    testWidgets('from one crossing of the grid to the next', (tester) async {
      await showPoint(
        tester,
        const DraggablePoint(
          xParam: 'a',
          yParam: 'b',
          snapMode: DragSnapMode.lockToGrid,
        ),
        at: const Offset(5, 5),
      );
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(place(), const Offset(0, 5));
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(place(), Offset.zero);
    });

    testWidgets('along its curve', (tester) async {
      await showPoint(
        tester,
        const DraggablePoint(
          xParam: 'a',
          yParam: 'b',
          dragMode: DragMode.alongSeries,
          seriesId: 'f',
        ),
        at: const Offset(0, 0),
        series: [FunctionSeries(expression: 'x/2', id: 'f')],
      );
      var last = 0.0;
      for (var i = 0; i < 3; i++) {
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(place().dx, greaterThan(last));
        expect(place().dy, closeTo(place().dx / 2, 1e-6));
        last = place().dx;
      }
    });

    testWidgets('evenly on a log axis', (tester) async {
      await showPoint(
        tester,
        const DraggablePoint(xParam: 'a', yParam: 'b'),
        at: const Offset(10, 2),
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        viewport: const ViewportSpec(
          xMin: 1,
          xMax: 1000,
          yMin: 0,
          yMax: 4,
          lockAspectRatio: false,
        ),
      );
      await press(tester, LogicalKeyboardKey.arrowRight);
      final once = place().dx;
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(place().dx / once, closeTo(once / 10, 1e-6));
    });

    testWidgets('no further than the edge of the view', (tester) async {
      await showPoint(
        tester,
        const DraggablePoint(xParam: 'a', yParam: 'b'),
        at: const Offset(9.7, 0),
      );
      for (var i = 0; i < 5; i++) {
        await press(tester, LogicalKeyboardKey.arrowRight);
      }
      expect(place(), const Offset(10, 0));
    });
  });

  testWidgets('the arrow keys move an image', (tester) async {
    Offset? moved;
    await show(
      tester,
      series: [
        ImageSeries(
          image: await tester.runAsync(
            () async => createTestImage(width: 4, height: 4),
          ),
          center: const PlotPoint.at(1, 1),
          width: 4,
          height: 4,
          interactive: true,
          label: 'map',
        ),
      ],
      onImage: (_, center) => moved = center,
      theme: const PlotTheme(legend: LegendStyle.hidden),
    );
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(moved, const Offset(0.5, 1));
  });

  testWidgets('a plot without keys has nothing for them', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    await tester.pumpWidget(
      MaterialApp(
        home: Plot(
          controller: controller,
          interaction: const PlotInteraction(enableKeyboard: false),
          parameters: const PlotParameters({'a': 1, 'b': 1}),
          draggablePoints: const [DraggablePoint(xParam: 'a', yParam: 'b')],
          spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MovableHandle), findsNothing);
    expect(findTooltip('Zoom In'), findsOneWidget, reason: 'without a key');
    debugDefaultTargetPlatformOverride = null;
  });
}
