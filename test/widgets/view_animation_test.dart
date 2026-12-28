import 'dart:ui' show AccessibilityFeatures;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

const _frame = Duration(milliseconds: 50);

void main() {
  late PlotController controller;
  setUp(() => controller = PlotController());

  final data = DataSeries(data: const [Offset(0, 0), Offset(4, 4)]);

  Widget page(Widget plot, {bool disableAnimations = false}) => MaterialApp(
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: Center(child: SizedBox.square(dimension: 400, child: plot)),
      ),
    ),
  );

  Future<void> show(
    WidgetTester tester, {
    ViewportSpec? viewport = const ViewportSpec.square(10),
    ScaleSpec? scale,
    List<PlotSeries>? series,
    PlotController? by,
    bool disableAnimations = false,
  }) => tester.pumpWidget(
    page(
      Plot(
        controller: by ?? controller,
        viewport: viewport,
        scale: scale,
        spec: PlotSpec(series: series ?? [data]),
      ),
      disableAnimations: disableAnimations,
    ),
  );

  /// The left, right, bottom and top of the view.
  List<double> view() {
    final bounds = controller.renderedBounds;
    return [bounds.xMin, bounds.xMax, bounds.yMin, bounds.yMax];
  }

  List<Matcher> at(double left, double right, double bottom, double top) => [
    for (final edge in [left, right, bottom, top]) closeTo(edge, 1e-6),
  ];

  /// The views of every 50 ms until nothing moves.
  Future<List<List<double>>> watch(WidgetTester tester) async {
    await tester.pump();
    final views = [view()];
    while (tester.binding.transientCallbackCount > 0) {
      await tester.pump(_frame);
      views.add(view());
    }
    await tester.pumpAndSettle();
    return views;
  }

  group('Home', () {
    testWidgets('shows the data after a zoom and a pan too', (tester) async {
      await show(tester);
      await tester.pumpAndSettle();
      controller.fitToData();
      await tester.pumpAndSettle();
      final home = view();
      controller.resetViewport();
      await tester.pumpAndSettle();

      controller.zoomIn();
      await tester.pumpAndSettle();
      controller.mutatePanZoom((view) => view.copyWith(panX: 7));
      controller.fitToData();
      await tester.pumpAndSettle();
      expect(view(), at(home[0], home[1], home[2], home[3]));
      expect(controller.panZoom, const PanZoom());
    });

    testWidgets('moves there and back without a jump', (tester) async {
      await show(tester);
      await tester.pumpAndSettle();
      controller.zoomIn();
      await tester.pumpAndSettle();
      for (final step in [
        controller.fitToData,
        controller.undo,
        controller.redo,
        controller.resetViewport,
      ]) {
        final from = view();
        step();
        final views = await watch(tester);
        expect(views.first, at(from[0], from[1], from[2], from[3]));
        expect(views.length, greaterThan(5));
        // Every edge goes one way only.
        for (var edge = 0; edge < 4; edge++) {
          final way = (views.last[edge] - views.first[edge]).sign;
          for (var i = 1; i < views.length; i++) {
            final step = views[i][edge] - views[i - 1][edge];
            expect(step * way, greaterThanOrEqualTo(-1e-6));
          }
        }
      }
    });

    testWidgets('moves by decades on a log axis', (tester) async {
      await show(
        tester,
        scale: ScaleSpec.logLog,
        viewport: const ViewportSpec(
          xMin: 1,
          xMax: 1e6,
          yMin: 1,
          yMax: 1e6,
          lockAspectRatio: false,
        ),
        series: [
          DataSeries(data: const [Offset(10, 20), Offset(300, 4000)]),
        ],
      );
      await tester.pumpAndSettle();
      controller.mutatePanZoom((view) => view.copyWith(panX: 1.5));
      controller.fitToData();
      final views = await watch(tester);
      expect(views.first[0], closeTo(31.6, 0.1));
      for (final view in views) {
        expect(view.every((edge) => edge > 0 && edge.isFinite), isTrue);
      }
      expect(views.last[1], inExclusiveRange(300, 1000));
    });

    testWidgets('can be undone, also from the middle', (tester) async {
      await show(tester);
      await tester.pumpAndSettle();
      controller.zoomIn();
      await tester.pumpAndSettle();
      final zoomed = view();
      controller.fitToData();
      await tester.pump();
      await tester.pump(_frame);
      controller.undo();
      await tester.pumpAndSettle();
      expect(view(), at(zoomed[0], zoomed[1], zoomed[2], zoomed[3]));
    });

    testWidgets('can be caught by a finger', (tester) async {
      await show(tester);
      await tester.pumpAndSettle();
      controller.fitToData();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final caught = view();
      final finger = await tester.startGesture(const Offset(400, 300));
      await finger.moveBy(const Offset(30, 0));
      await finger.moveBy(const Offset(30, 0));
      await tester.pumpAndSettle();
      await finger.up();
      await tester.pumpAndSettle();
      expect(view()[2], closeTo(caught[2], 1e-6));
      expect(view()[0], lessThan(caught[0]));
      expect(controller.canUndo, isTrue);
    });
  });

  testWidgets('a deep zoom keeps its target in view', (tester) async {
    await show(tester);
    await tester.pumpAndSettle();
    controller.zoomToRegion(xMin: 8, xMax: 9, yMin: 8, yMax: 9);
    for (final [left, right, bottom, top] in await watch(tester)) {
      expect(left, lessThanOrEqualTo(8 + 1e-6));
      expect(right, greaterThanOrEqualTo(9 - 1e-6));
      expect(bottom, lessThanOrEqualTo(8 + 1e-6));
      expect(top, greaterThanOrEqualTo(9 - 1e-6));
    }
    expect(view(), at(8, 9, 8, 9));
  });

  group('A move that is still running', () {
    Future<void> start(WidgetTester tester) async {
      await show(tester);
      await tester.pumpAndSettle();
      controller.zoomIn();
      await tester.pump();
      await tester.pump(_frame);
    }

    testWidgets('gives way to what the app sets', (tester) async {
      await start(tester);
      controller.mutatePanZoom((_) => const PanZoom(panX: 5));
      await tester.pumpAndSettle();
      expect(controller.panZoom, const PanZoom(panX: 5));
    });

    testWidgets('gives way to other bounds', (tester) async {
      await start(tester);
      await show(tester, viewport: const ViewportSpec.square(3));
      await tester.pumpAndSettle();
      expect(view(), at(-3, 3, -3, 3));
    });

    testWidgets('is one step for undo', (tester) async {
      await start(tester);
      await tester.pumpAndSettle();
      controller.zoomIn();
      await tester.pump();
      await tester.pump(_frame);
      controller.undo();
      await tester.pumpAndSettle();
      expect(controller.panZoom.zoom, 1.5);
    });

    testWidgets('arrives with another controller as well', (tester) async {
      await start(tester);
      final other = PlotController();
      await show(tester, by: other);
      await tester.pumpAndSettle();
      expect(other.panZoom.zoom, closeTo(1.5, 1e-9));
    });

    testWidgets('ends with the plot', (tester) async {
      await start(tester);
      await tester.pumpWidget(const SizedBox());
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('With less motion', () {
    testWidgets('the view is there at once, and undo knows it', (tester) async {
      await show(tester, disableAnimations: true);
      await tester.pumpAndSettle();
      controller.zoomIn();
      expect(controller.panZoom.zoom, 1.5);
      controller.fitToData();
      expect(controller.panZoom, const PanZoom());
      await tester.pump();
      expect(view()[1], lessThan(5));
      controller.undo();
      expect(controller.panZoom.zoom, 1.5);
      await tester.pumpAndSettle();
    });

    testWidgets('on an iPhone too', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const _ReduceMotion();
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await show(tester);
      await tester.pumpAndSettle();
      controller.zoomIn();
      expect(controller.panZoom.zoom, 1.5);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('the other series fade back when none is selected', (
    tester,
  ) async {
    final lines = [
      FunctionSeries(expression: 'x'),
      FunctionSeries(expression: '-x'),
    ];
    await show(tester, series: lines);
    await tester.pumpAndSettle();
    StaticPlotPainter painter() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<StaticPlotPainter>()
        .last;

    controller.selectSeries([lines.first]);
    await tester.pumpAndSettle();
    expect(painter().nonSelectedAlpha, closeTo(0.15, 1e-9));
    controller.selectSeries(const []);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(painter().nonSelectedAlpha, closeTo(0.575, 1e-9));
    expect(painter().selectedSeries, [lines.first]);
    await tester.pumpAndSettle();
    expect(painter().nonSelectedAlpha, 1);
    expect(painter().selectedSeries, isEmpty);
  });
}

class _ReduceMotion implements AccessibilityFeatures {
  const _ReduceMotion();

  @override
  bool get reduceMotion => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => false;
}
