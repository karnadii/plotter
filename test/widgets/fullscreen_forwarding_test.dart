// The fullscreen route mirrors its parent Plot instead of snapshotting a few
// settings, and two controller/renderer wiring bugs found in the API review:
// `renderers` changes on a live Plot, and
// `PlotWiring.initialPanZoom` with a shared controller.

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/control_dock.dart';

Finder findTooltip(Pattern message) => find.byWidgetPredicate((widget) {
  if (widget is! Tooltip) return false;
  final text = widget.message ?? widget.richMessage?.toPlainText() ?? '';
  return message is RegExp ? message.hasMatch(text) : text == message;
});

const _surface = Size(400, 400);

final class _HostSeries extends PlotSeries {
  _HostSeries() : super(label: 'host');

  @override
  List<Object?> get props => baseProps;

  @override
  String defaultLabel(int index) => 'host';
}

final class _CountingRenderer extends SeriesRenderer {
  int renders = 0;

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    renders++;
  }
}

class _BadgeOverlay extends PlotOverlay {
  const _BadgeOverlay() : super();

  @override
  Widget build(BuildContext context, PlotOverlayContext plot) =>
      const Align(alignment: Alignment.bottomLeft, child: Text('badge'));
}

/// A small plot on top of the other.
class _InsetOverlay extends PlotOverlay {
  const _InsetOverlay();

  @override
  Widget build(BuildContext context, PlotOverlayContext plot) => Align(
    child: SizedBox.square(
      dimension: 200,
      child: Plot(spec: PlotSpec(series: const [])),
    ),
  );
}

class _Shouting extends PlotLocalizations {
  const _Shouting();

  @override
  String get dockExitFullscreen => 'EXIT FULLSCREEN';
}

void _useSurface(WidgetTester tester) {
  tester.view.physicalSize = _surface;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _app(Widget plot) => MaterialApp(
  home: Scaffold(
    body: SizedBox.fromSize(size: _surface, child: plot),
  ),
);

void main() {
  group('fullscreen mirrors the parent Plot', () {
    testWidgets('carries every parameter into the fullscreen plot', (
      tester,
    ) async {
      _useSurface(tester);
      final controller = PlotController();
      addTearDown(controller.dispose);
      final renderers = PlotRenderers(
        series: {_HostSeries: _CountingRenderer()},
        chrome: const {ChromeLayer.grid: GridChromeRenderer()},
      );
      final dock = [
        PlotDockItem(icon: Icons.favorite, tooltip: 'Like', onPressed: () {}),
      ];
      const overlays = [_BadgeOverlay()];
      const annotations = [VerticalLineAnnotation(x: 1)];
      const draggable = [DraggablePoint(xParam: 'a', yParam: 'b')];
      Widget latex(BuildContext c, LatexAnnotation a) => const SizedBox();
      Widget legend(BuildContext c, PlotSeries s, String l) => Text(l);
      Widget text(BuildContext c, TextSeries s) => const SizedBox();
      void onImage(ImageSeries s, Offset o) {}
      const tool = PlotTool();
      const engine = PlotChromeConfig(
        opacity: OpacityLayers.opaque,
        targetPixelGap: 120,
        smallCanvasGap: 120,
      );

      await tester.pumpWidget(
        _app(
          Plot(
            spec: PlotSpec(series: [_HostSeries()]),
            viewport: const ViewportSpec(xMin: -3, xMax: 3, yMin: -2, yMax: 2),
            annotations: annotations,
            latexBuilder: latex,
            legendLabelBuilder: legend,
            textSeriesBuilder: text,
            onImagePositionChanged: onImage,
            parameters: const PlotParameters({'a': 2}),
            draggablePoints: draggable,
            tool: tool,
            controller: controller,
            dockItems: dock,
            overlays: overlays,
            chromeConfig: engine,
            renderers: renderers,
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.toggleFullscreen();
      await tester.pumpAndSettle();

      final inner = tester.widgetList<Plot>(find.byType(Plot)).last;
      expect(inner.renderers, same(renderers));
      expect(inner.renderers.chrome, same(renderers.chrome));
      expect(inner.chromeConfig, engine);
      expect(inner.latexBuilder, same(latex));
      expect(inner.legendLabelBuilder, same(legend));
      expect(inner.textSeriesBuilder, same(text));
      expect(inner.onImagePositionChanged, same(onImage));
      expect(inner.annotations, same(annotations));
      expect(inner.parameters, const PlotParameters({'a': 2}));
      expect(inner.draggablePoints, same(draggable));
      expect(inner.tool, same(tool));
      expect(inner.dockItems, same(dock));
      expect(inner.overlays, same(overlays));
      expect(inner.controller, same(controller));
      expect(
        inner.viewport,
        const ViewportSpec(xMin: -3, xMax: 3, yMin: -2, yMax: 2),
      );
      expect(find.byIcon(Icons.favorite), findsWidgets);
      expect(find.text('badge'), findsWidgets);
    });

    testWidgets('parameter updates reach an open fullscreen plot', (
      tester,
    ) async {
      _useSurface(tester);
      final controller = PlotController();
      addTearDown(controller.dispose);
      final spec = PlotSpec(series: [FunctionSeries(expression: 'a*x')]);
      Widget build(double a) => _app(
        Plot(
          spec: spec,
          parameters: PlotParameters({'a': a}),
          controller: controller,
        ),
      );

      await tester.pumpWidget(build(1));
      await tester.pumpAndSettle();
      controller.toggleFullscreen();
      await tester.pumpAndSettle();

      Plot inner() => tester.widgetList<Plot>(find.byType(Plot)).last;
      expect(inner().parameters['a'], 1);

      await tester.pumpWidget(build(3));
      await tester.pumpAndSettle();
      expect(inner().parameters['a'], 3);
    });

    testWidgets('goes back to the page where fullscreen left it', (
      tester,
    ) async {
      _useSurface(tester);
      await tester.pumpWidget(
        _app(
          Plot(
            spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open through the dock the way a user does.
      tester.widget<ControlDock>(find.byType(ControlDock)).onToggleFullscreen();
      await tester.pumpAndSettle();

      // Scroll-zoom the fullscreen plot, then exit.
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(const Offset(200, 200)));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -200)));
      await tester.pumpAndSettle();
      tester
          .widgetList<ControlDock>(find.byType(ControlDock))
          .last
          .onToggleFullscreen();
      await tester.pumpAndSettle();

      final dock = tester.widget<ControlDock>(find.byType(ControlDock));
      expect(dock.isFullscreen, isFalse);
      expect(dock.panZoom.zoom, isNot(1.0));
    });

    testWidgets('Home on the page is Home in fullscreen, and back', (
      tester,
    ) async {
      _useSurface(tester);
      final controller = PlotController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          Plot(
            controller: controller,
            viewport: const ViewportSpec.square(10),
            spec: PlotSpec(
              series: [
                DataSeries(data: const [Offset(0, 0), Offset(4, 4)]),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      double top() => controller.renderedBounds.yMax;

      controller.fitToData();
      await tester.pumpAndSettle();
      final home = top();
      expect(home, lessThan(5));
      controller.toggleFullscreen();
      await tester.pumpAndSettle();
      expect(top(), closeTo(home, 1e-9));
      controller.resetViewport();
      await tester.pumpAndSettle();
      expect(top(), closeTo(10, 1e-9));
      controller.fitToData();
      await tester.pumpAndSettle();
      controller.toggleFullscreen();
      await tester.pumpAndSettle();
      expect(top(), closeTo(home, 1e-9));
    });

    testWidgets('a plot inside the fullscreen plot is not fullscreen', (
      tester,
    ) async {
      _useSurface(tester);
      final controller = PlotController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          Plot(
            controller: controller,
            spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
            overlays: const [_InsetOverlay()],
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.toggleFullscreen();
      await tester.pumpAndSettle();
      final docks = tester.widgetList<ControlDock>(find.byType(ControlDock));
      expect(docks.where((dock) => dock.isFullscreen), hasLength(1));
      expect(docks.length, 2);
    });

    testWidgets('controller returns to the outer plot after pop', (
      tester,
    ) async {
      _useSurface(tester);
      final controller = PlotController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          Plot(
            spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
            controller: controller,
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.toggleFullscreen();
      await tester.pumpAndSettle();
      controller.zoomIn();
      await tester.pumpAndSettle();
      final zoomed = controller.panZoom;
      expect(zoomed.zoom, greaterThan(1.0));

      controller.toggleFullscreen();
      await tester.pumpAndSettle();

      expect(find.byType(Plot), findsOneWidget);
      expect(controller.isAttached, isTrue);
      expect(controller.panZoom.zoom, closeTo(zoomed.zoom, 1e-9));
      controller.zoomIn();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('fullscreen keeps the colors and the language of its page', (
    tester,
  ) async {
    _useSurface(tester);
    final controller = PlotController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Theme(
            data: ThemeData.dark(),
            child: Localizations.override(
              context: context,
              delegates: const [
                PlotLocalizationsDelegate({'en': _Shouting()}),
              ],
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Plot(
                  controller: controller,
                  spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.toggleFullscreen();
    await tester.pumpAndSettle();
    expect(findTooltip(RegExp('^EXIT FULLSCREEN')), findsOneWidget);
    final context = tester.element(find.byType(Plot));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(Directionality.of(context), TextDirection.rtl);
  });

  group('live Plot wiring', () {
    testWidgets('swapping renderers on a mounted Plot takes effect', (
      tester,
    ) async {
      _useSurface(tester);
      final first = _CountingRenderer();
      final second = _CountingRenderer();
      final spec = PlotSpec(series: [_HostSeries()]);
      Widget build(_CountingRenderer r) => _app(
        Plot(
          spec: spec,
          renderers: PlotRenderers(series: {_HostSeries: r}),
        ),
      );

      await tester.pumpWidget(build(first));
      await tester.pumpAndSettle();
      expect(first.renders, greaterThan(0));
      expect(second.renders, 0);

      final before = first.renders;
      await tester.pumpWidget(build(second));
      await tester.pumpAndSettle();
      expect(second.renders, greaterThan(0));
      expect(first.renders, before);
    });

    testWidgets('initialPanZoom seeds a plot that has a controller', (
      tester,
    ) async {
      _useSurface(tester);
      final controller = PlotController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          Plot(
            spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
            controller: controller,
            initialPanZoom: const PanZoom(zoom: 2),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.panZoom.zoom, 2);
    });
  });
}
