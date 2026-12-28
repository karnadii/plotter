import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/interaction_handler.dart';

/// What a screen reader says about a plot.
///
/// The data-area Semantics value speaks a structured summary: the bounds,
/// the series, the selected series, and the snapped or selected POI. Update triggers reuse the overlay layer's signals
/// (no new notifiers, no extra sampling passes).
void main() {
  group('a11y readout l10n fragments', () {
    test('English defaults compose short screen-reader sentences', () {
      const loc = PlotLocalizations();
      expect(loc.plotSemanticsLabel(), 'Plot');
      expect(loc.plotSemanticsLabel(title: ''), 'Plot');
      expect(loc.plotSemanticsLabel(title: 'Waves'), 'Plot: Waves');
      expect(
        loc.plotSemanticsSelectedSeries(const ['sin(x)']),
        'Selected: sin(x).',
      );
      expect(
        loc.plotSemanticsSelectedSeries(const ['sin(x)', 'Circle 2']),
        'Selected 2 series: sin(x), Circle 2.',
      );
      expect(
        loc.plotSemanticsPoi('Root', '(1, 0)', 'x - 1'),
        'Root at (1, 0), x - 1',
      );
      expect(loc.plotSemanticsSnap('sin(x)', '(0, 0)'), 'On sin(x) at (0, 0).');
    });
  });

  group('Plot data-area readout', () {
    const bounds = ViewportSpec(
      xMin: -10,
      xMax: 10,
      yMin: -10,
      yMax: 10,
      lockAspectRatio: false,
    );

    Future<void> pumpTwoSeries(
      WidgetTester tester,
      PlotController controller,
      PlotSeries a,
      PlotSeries b,
    ) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(series: [a, b]),
                theme: PlotTheme.light(),
                viewport: bounds,
                controller: controller,
              ),
            ),
          ),
        ),
      );
    }

    SemanticsNode dataArea(WidgetTester tester) {
      return tester.getSemantics(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.container &&
              (w.properties.label?.contains('Plot') ?? false),
        ),
      );
    }

    testWidgets('speaks series, then selection when set', (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      final controller = PlotController();
      final line = FunctionSeries(expression: 'x', label: 'line');
      final parabola = FunctionSeries(
        expression: 'x^2 - 1',
        label: 'parabola',
        style: const SeriesStyle(showPois: true),
      );
      await pumpTwoSeries(tester, controller, line, parabola);
      await tester.pumpAndSettle();

      var node = dataArea(tester);
      expect(node.value, contains('Showing 2 series'));
      expect(node.value, contains('line'));
      expect(node.value, contains('parabola'));
      expect(node.value, isNot(contains('Selected:')));

      controller.selectSeries([line]);
      await tester.pump();
      node = dataArea(tester);
      expect(node.value, contains('Showing 2 series'));
      expect(node.value, contains('Selected: line.'));

      controller.dispose();
      semanticsHandle.dispose();
    });

    testWidgets('speaks the selected POI kind and coordinates', (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      final controller = PlotController();
      final line = FunctionSeries(expression: 'x', label: 'line');
      final parabola = FunctionSeries(
        expression: 'x^2 - 1',
        label: 'parabola',
        style: const SeriesStyle(showPois: true),
      );
      await pumpTwoSeries(tester, controller, line, parabola);
      await tester.pumpAndSettle();

      // POI hit-testing defaults to onSelected: select first so the
      // markers are tappable (same instance → identical() gate passes).
      controller.selectSeries([parabola]);
      await tester.pumpAndSettle();

      final state = controller.plotState!;
      final frame = state.frame!;
      // Mirror the plot's resolved config exactly (explicit style +
      // bounds, default grid/axes/scale, identity viewport) so the
      // math→pixel mapping matches the handler's own space.
      final mirrorConfig = ResolvedConfig(
        viewport: bounds,
        theme: PlotTheme.light(),
      );
      final ctx = PlotRenderContext(
        mirrorConfig,
        const PanZoom(),
        const Size(400, 300),
      );
      SampledPoint? root;
      for (final s in frame.series) {
        if (s is! SampledCurveSeries) continue;
        for (final p in s.curve.pois) {
          if (p.poiKind == PoiKind.root && p.x > 0) root = p;
        }
      }
      expect(root, isNotNull, reason: 'sampler should find the +1 root');
      final tapAt = Offset(
        ctx.mapX(root!.x),
        ctx.mapYForAxis(root.y, YAxisSide.left),
      );
      state.interactionHandler.onTap(
        _TapUpForTest(tapAt),
        const Size(400, 300),
        frame,
      );
      await tester.pump();

      expect(state.interactionHandler.activePoi, isNotNull);
      final spoken = find.semantics.byLabel('Root at (1, 0), parabola');
      expect(spoken, findsOne);
      expect(
        spoken.evaluate().single,
        isSemantics(isLiveRegion: true),
        reason: 'it is said without moving there',
      );
      controller.dispose();
      semanticsHandle.dispose();
    });

    testWidgets('speaks the snap highlight when no POI is selected', (
      tester,
    ) async {
      final semanticsHandle = tester.ensureSemantics();
      final controller = PlotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [FunctionSeries(expression: 'x', label: 'line')],
                ),
                theme: PlotTheme.light(),
                viewport: bounds,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final state = controller.plotState!;
      final frame = state.frame!;
      expect(state.interactionHandler.activePoi, isNull);
      // Hover exactly on the curve point (0, 0) using the same
      // mirrored mapping as the POI test.
      final mirrorConfig = ResolvedConfig(
        viewport: bounds,
        theme: PlotTheme.light(),
      );
      final ctx = PlotRenderContext(
        mirrorConfig,
        const PanZoom(),
        const Size(400, 300),
      );
      final onCurve = Offset(ctx.mapX(0), ctx.mapYForAxis(0, YAxisSide.left));
      state.interactionHandler.onHover(
        PointerHoverEvent(position: onCurve),
        const Size(400, 300),
        frame,
      );
      await tester.pump();

      expect(state.interactionHandler.snapResult, isNotNull);
      final node = dataArea(tester);
      expect(node.value, contains(' On line at ('));
      controller.dispose();
      semanticsHandle.dispose();
    });

    testWidgets('selected POI suppresses the snap fragment', (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      final controller = PlotController();
      final line = FunctionSeries(expression: 'x', label: 'line');
      final parabola = FunctionSeries(
        expression: 'x^2 - 1',
        label: 'parabola',
        style: const SeriesStyle(showPois: true),
      );
      await pumpTwoSeries(tester, controller, line, parabola);
      await tester.pumpAndSettle();

      controller.selectSeries([parabola]);
      await tester.pumpAndSettle();

      final state = controller.plotState!;
      final frame = state.frame!;
      final mirrorConfig = ResolvedConfig(
        viewport: bounds,
        theme: PlotTheme.light(),
      );
      final ctx = PlotRenderContext(
        mirrorConfig,
        const PanZoom(),
        const Size(400, 300),
      );
      SampledPoint? root;
      for (final s in frame.series) {
        if (s is! SampledCurveSeries) continue;
        for (final p in s.curve.pois) {
          if (p.poiKind == PoiKind.root && p.x > 0) root = p;
        }
      }
      expect(root, isNotNull, reason: 'sampler should find the +1 root');
      state.interactionHandler.onTap(
        _TapUpForTest(
          Offset(ctx.mapX(root!.x), ctx.mapYForAxis(root.y, YAxisSide.left)),
        ),
        const Size(400, 300),
        frame,
      );
      // Hover on the line so a snap highlight is also live.
      final onCurve = Offset(ctx.mapX(0), ctx.mapYForAxis(0, YAxisSide.left));
      state.interactionHandler.onHover(
        PointerHoverEvent(position: onCurve),
        const Size(400, 300),
        frame,
      );
      await tester.pump();

      expect(state.interactionHandler.activePoi, isNotNull);
      expect(state.interactionHandler.snapResult, isNotNull);
      expect(find.semantics.byLabel(RegExp('^Root at')), findsOne);
      expect(dataArea(tester).value, isNot(contains(' On ')));
      controller.dispose();
      semanticsHandle.dispose();
    });

    testWidgets('readout follows viewport changes', (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      final controller = PlotController();
      await pumpTwoSeries(
        tester,
        controller,
        FunctionSeries(expression: 'x', label: 'a'),
        FunctionSeries(expression: 'x^2', label: 'b'),
      );
      await tester.pumpAndSettle();

      final before = dataArea(tester).value;
      expect(before, contains('X from -10 to 10'));
      controller.zoomIn();
      await tester.pumpAndSettle();
      final after = dataArea(tester).value;
      expect(after, isNot(equals(before)));
      controller.dispose();
      semanticsHandle.dispose();
    });

    testWidgets('data area contributes no tap action of its own', (
      tester,
    ) async {
      final semanticsHandle = tester.ensureSemantics();
      final controller = PlotController();
      await pumpTwoSeries(
        tester,
        controller,
        FunctionSeries(expression: 'x', label: 'a'),
        FunctionSeries(expression: 'x^2', label: 'b'),
      );
      await tester.pumpAndSettle();

      final node = dataArea(tester);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      controller.dispose();
      semanticsHandle.dispose();
    });
  });

  group('StaticPlot data-area readout', () {
    testWidgets('exposes label + bounds + series names', (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: StaticPlot(
                spec: PlotSpec(
                  series: [FunctionSeries(expression: 'x', label: 'thumb')],
                ),
                viewport: const ViewportSpec(
                  xMin: 0,
                  xMax: 5,
                  yMin: 0,
                  yMax: 5,
                  lockAspectRatio: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final node = tester.getSemantics(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.container &&
              (w.properties.label?.contains('Plot') ?? false),
        ),
      );
      expect(node.label, contains('Plot'));
      expect(node.value, contains('thumb'));
      expect(node.value, contains('X from 0 to 5'));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      semanticsHandle.dispose();
    });
  });
}

/// Minimal tap stub — the handler only reads localPosition.
class _TapUpForTest extends TapUpDetails {
  _TapUpForTest(Offset local)
    : super(
        globalPosition: local,
        localPosition: local,
        kind: PointerDeviceKind.touch,
      );
}
