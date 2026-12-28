import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/legend_row.dart';

const _view = ViewportSpec(
  xMin: -10,
  xMax: 10,
  yMin: -10,
  yMax: 10,
  lockAspectRatio: false,
);

Widget _app(Widget plot) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(supportsAnnounce: true),
      child: Center(child: SizedBox(width: 600, height: 500, child: plot)),
    ),
  ),
);

void main() {
  late PlotController controller;
  setUp(() => controller = PlotController());
  tearDown(() => controller.dispose());

  SemanticsNode plotNode() =>
      find.semantics.byLabel(RegExp('^Plot')).evaluate().single;

  Set<String> actionsOf(SemanticsNode node) => {
    for (final id
        in node.getSemanticsData().customSemanticsActionIds ?? const <int>[])
      CustomSemanticsAction.getAction(id)!.label!,
  };

  void act(WidgetTester tester, SemanticsNode node, String action) =>
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: action),
        ),
      );

  Widget parabola({
    bool isStatic = false,
    PlotInteraction? interaction,
    List<PlotOverlay> overlays = const [],
  }) {
    final spec = PlotSpec(
      title: 'Fall',
      series: [
        FunctionSeries(expression: 'x^2 - 4', label: 'height'),
        FunctionSeries(expression: 'x'),
      ],
    );
    return _app(
      isStatic
          ? StaticPlot(spec: spec, viewport: _view)
          : Plot(
              spec: spec,
              viewport: _view,
              controller: controller,
              overlays: overlays,
              interaction:
                  interaction ??
                  const PlotInteraction(poiVisibility: PoiVisibility.always),
            ),
    );
  }

  for (final brightness in Brightness.values) {
    testWidgets('meets the guidelines in ${brightness.name}', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Plot(
            controller: controller,
            spec: PlotSpec(
              series: [FunctionSeries(expression: 'sin(x)', label: 'sine')],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      controller.setHelpOverlayVisible(true);
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }

  testWidgets('the plot is one thing with a name and actions', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(parabola());
    await tester.pumpAndSettle();
    final node = plotNode();
    expect(node.label, 'Plot: Fall');
    expect(
      node.value,
      'X from -10 to 10, Y from -10 to 10. '
      'Showing 2 series: Function: height, Function: x.',
    );
    expect(node, isSemantics(isFocusable: true, hasTapAction: false));
    expect(actionsOf(node), {
      'Next key point',
      'Previous key point',
      'Move left',
      'Move right',
      'Move up',
      'Move down',
      'Zoom In',
      'Zoom Out',
    });
    handle.dispose();
  });

  testWidgets('it offers only what the plot allows', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      parabola(
        interaction: const PlotInteraction(
          enablePan: false,
          enableZoom: false,
          poiVisibility: PoiVisibility.none,
          enableKeyboard: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(actionsOf(plotNode()), isEmpty);
    expect(plotNode(), isSemantics(isFocusable: false));
    handle.dispose();
  });

  testWidgets('its actions move the view and say what is in it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(parabola());
    await tester.pumpAndSettle();
    act(tester, plotNode(), 'Move right');
    expect(tester.takeAnnouncements().single.message, startsWith('X from -9'));
    await tester.pumpAndSettle();
    expect(plotNode().value, startsWith('X from -9 to 11, Y from -10 to 10.'));
    act(tester, plotNode(), 'Zoom In');
    await tester.pumpAndSettle();
    expect(controller.panZoom.zoom, greaterThan(1));
    expect(tester.takeAnnouncements(), hasLength(1));
    handle.dispose();
  });

  testWidgets('a point of interest is said when it gets selected', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(parabola());
    await tester.pumpAndSettle();
    expect(find.semantics.byFlag(SemanticsFlag.isLiveRegion), findsNothing);
    for (final text in [
      'Root at (-2, 0), height',
      'Minimum at (0, -4), height',
    ]) {
      act(tester, plotNode(), 'Next key point');
      await tester.pumpAndSettle();
      if (text.startsWith('Minimum')) {
        while (find.semantics.byLabel(text).evaluate().isEmpty) {
          act(tester, plotNode(), 'Next key point');
          await tester.pumpAndSettle();
        }
      }
      expect(
        find.semantics.byLabel(text).evaluate().single,
        isSemantics(isLiveRegion: true),
      );
    }
    handle.dispose();
  });

  testWidgets('a draggable point has a name, a place and moves', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        Plot(
          controller: controller,
          viewport: _view,
          parameters: const PlotParameters({'a': 1, 'b': 2}),
          draggablePoints: const [
            DraggablePoint(xParam: 'a', yParam: 'b', label: 'A'),
            DraggablePoint(
              xParam: 'b',
              yParam: 'a',
              dragMode: DragMode.vertical,
            ),
          ],
          spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final node = find.semantics.byLabel('A').evaluate().single;
    expect(node.value, '(1, 2)');
    expect(actionsOf(node), {
      'Move left',
      'Move right',
      'Move up',
      'Move down',
    });
    // Without a label it goes by its parameter.
    final other = find.semantics.byLabel('b').evaluate().single;
    expect(actionsOf(other), {'Move up', 'Move down'});

    act(tester, node, 'Move up');
    await tester.pumpAndSettle();
    expect(controller.parameters.values['b'], 2.5);
    expect(tester.takeAnnouncements().single.message, '(1, 2.5)');
    handle.dispose();
  });

  testWidgets('a tap on the plot from a screen reader selects nothing', (
    tester,
  ) async {
    // Such a tap has no place, and used to select what was in the corner.
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(parabola());
    await tester.pumpAndSettle();
    for (final node
        in find.semantics.byAction(SemanticsAction.tap).evaluate()) {
      expect(node, isSemantics(isButton: true), reason: node.label);
    }
    handle.dispose();
  });

  testWidgets('the legend says which series is selected', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(parabola());
    await tester.pumpAndSettle();
    SemanticsNode row() => find.semantics.byLabel('height').evaluate().single;
    expect(row(), isSemantics(isButton: true, isSelected: false));
    row().owner!.performAction(row().id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(row(), isSemantics(isButton: true, isSelected: true));
    expect(plotNode().value, endsWith(' Selected: height.'));
    handle.dispose();
  });

  testWidgets('a label of its own does not take the name from a row', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        Plot(
          spec: PlotSpec(
            series: [FunctionSeries(expression: 'x', label: 'line')],
          ),
          legendLabelBuilder: (_, _, _) => const Icon(Icons.show_chart),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('line'), findsOne);
    handle.dispose();
  });

  testWidgets('the help hides what is behind it', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(parabola());
    controller.setHelpOverlayVisible(true);
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel(RegExp('^Plot')), findsNothing);
    expect(find.semantics.byLabel('Zoom In'), findsNothing);
    final dialog = find.semantics.byLabel('Controls').evaluate().single;
    expect(dialog, isSemantics(scopesRoute: true, namesRoute: true));
    controller.setHelpOverlayVisible(false);
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('Zoom In'), findsOne);
    handle.dispose();
  });

  testWidgets('a static plot is a picture without buttons', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(parabola(isStatic: true));
    await tester.pumpAndSettle();
    expect(plotNode(), isSemantics(isImage: true));
    expect(plotNode().value, contains('Function: height'));
    expect(find.byType(LegendRow), findsNWidgets(2));
    expect(find.semantics.byAction(SemanticsAction.tap), findsNothing);
    handle.dispose();
  });

  testWidgets('an unnamed shape is not called twice', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        Plot(
          spec: PlotSpec(
            series: [
              CircleSeries(center: PlotPoint.zero, radius: '2'),
              CircleSeries(center: PlotPoint.zero, radius: '3', label: 'c'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(plotNode().value, endsWith('2 series: Circle 1, Circle: c.'));
    handle.dispose();
  });

  group('the view is said', () {
    Future<String> viewOf(WidgetTester tester, Widget plot) async {
      await tester.pumpWidget(_app(plot));
      await tester.pumpAndSettle();
      return plotNode().value.split('. ').first;
    }

    testWidgets('with the titles of the axes', (tester) async {
      final handle = tester.ensureSemantics();
      final view = await viewOf(
        tester,
        Plot(
          viewport: _view,
          xAxis: const AxisStyle(title: 'Time in s'),
          spec: PlotSpec(series: const []),
        ),
      );
      expect(view, 'Time in s from -10 to 10, Y from -10 to 10');
      handle.dispose();
    });

    testWidgets('as dates on an axis of dates', (tester) async {
      final handle = tester.ensureSemantics();
      double ms(int day, [int hour = 0]) =>
          DateTime(2026, 12, day, hour).millisecondsSinceEpoch.toDouble();
      for (final (from, to, text) in [
        (ms(1), ms(28), '2026-12-01 to 2026-12-28'),
        (ms(1, 9), ms(1, 17), '2026-12-01 09:00 to 2026-12-01 17:00'),
      ]) {
        final view = await viewOf(
          tester,
          Plot(
            key: UniqueKey(),
            viewport: ViewportSpec(
              xMin: from,
              xMax: to,
              yMin: 0,
              yMax: 1,
              lockAspectRatio: false,
            ),
            scale: const ScaleSpec(xAxisType: AxisType.dateTime),
            spec: PlotSpec(series: const []),
          ),
        );
        expect(view, 'X from $text, Y from 0 to 1');
      }
      handle.dispose();
    });
  });

  testWidgets('the card of a point can be closed by name', (tester) async {
    final handle = tester.ensureSemantics();
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await tester.pumpWidget(parabola(overlays: const [PoiDetailCardOverlay()]));
    await tester.pumpAndSettle();
    controller.requestKeyboardFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);
    await tester.pumpAndSettle();
    final close = find.semantics.byLabel('Close').evaluate().single;
    expect(close.rect.size, const Size(44, 44));
    close.owner!.performAction(close.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(controller.activePoi, isNull);
    debugDefaultTargetPlatformOverride = null;
    handle.dispose();
  });
}
