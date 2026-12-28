import 'dart:ui' show PointerDeviceKind, SemanticsAction;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

Finder findTooltip(Pattern message) => find.byWidgetPredicate((widget) {
  if (widget is! Tooltip) return false;
  final text = widget.message ?? widget.richMessage?.toPlainText() ?? '';
  return message is RegExp ? message.hasMatch(text) : text == message;
});

const _bounds = ViewportSpec(
  xMin: -5,
  xMax: 5,
  yMin: -5,
  yMax: 5,
  lockAspectRatio: false,
);
Widget _app(Widget body) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 400, height: 300, child: body)),
);
PlotSpec _spec({String? title}) => PlotSpec(
  title: title,
  series: [FunctionSeries(expression: '3*sin(x)')],
);

class _Sampler implements PlotSampler {
  @override
  Future<PlotFrame> sample(PlotSampleRequest request) async =>
      PlotFrame(revision: request.revision, series: const []);
}

class _French extends PlotLocalizations {
  const _French();
  @override
  String get dockZoomIn => 'Zoomer';
  @override
  String get helpDialogTitle => 'Commandes';
  @override
  String poiKindLabel(PoiKind kind) => kind.name;
}

class _FrenchDelegate extends LocalizationsDelegate<PlotLocalizations> {
  const _FrenchDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'fr';
  @override
  Future<PlotLocalizations> load(Locale locale) async => const _French();
  @override
  bool shouldReload(_FrenchDelegate old) => false;
}

void main() {
  testWidgets('switches live locale for dock and help', (tester) async {
    Widget build(String language) => _app(
      Localizations(
        locale: Locale(language),
        delegates: const [
          _FrenchDelegate(),
          DefaultWidgetsLocalizations.delegate,
          DefaultMaterialLocalizations.delegate,
        ],
        child: Plot(spec: _spec()),
      ),
    );
    await tester.pumpWidget(build('en'));
    await tester.pumpAndSettle();
    expect(findTooltip('Zoom In (+)'), findsOneWidget);
    await tester.pumpWidget(build('fr'));
    await tester.pumpAndSettle();
    expect(findTooltip('Zoomer (+)'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.help_outline));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Commandes'), findsWidgets);
    await tester.pumpWidget(build('en'));
    await tester.pumpAndSettle();
    expect(find.text('Controls'), findsWidgets);
  });

  testWidgets('updates the configured and spoken plot title', (tester) async {
    Widget build(String? title) => _app(
      Plot(
        spec: _spec(title: title),
        viewport: _bounds,
      ),
    );
    for (final title in ['First', 'Second', null]) {
      await tester.pumpWidget(build(title));
      await tester.pumpAndSettle();
      final name = title == null ? 'Plot' : 'Plot: $title';
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == name,
        ),
        findsOneWidget,
      );
    }
  });

  for (final keyboard in [true, false]) {
    testWidgets('Home reset restores bounds via keyboard=$keyboard', (
      tester,
    ) async {
      final controller = PlotController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(Plot(spec: _spec(), viewport: _bounds, controller: controller)),
      );
      await tester.pumpAndSettle();
      final initial = controller.renderedBounds;
      controller.fitToData();
      await tester.pumpAndSettle();
      expect(controller.renderedBounds.yMax, lessThan(initial.yMax));
      if (keyboard) {
        controller.requestKeyboardFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      } else {
        await tester.tapAt(const Offset(150, 150));
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(const Offset(150, 150));
      }
      await tester.pumpAndSettle();
      expect(controller.renderedBounds.yMax, initial.yMax);
    });
  }

  testWidgets('unused keys propagate, open help consumes Escape', (
    tester,
  ) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    final keys = <LogicalKeyboardKey>[];
    await tester.pumpWidget(
      _app(
        Focus(
          onKeyEvent: (node, event) {
            if (event is KeyDownEvent) keys.add(event.logicalKey);
            return KeyEventResult.handled;
          },
          child: Plot(spec: _spec(), controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.requestKeyboardFocus();
    await tester.pump();
    for (final key in [
      LogicalKeyboardKey.keyY,
      LogicalKeyboardKey.keyZ,
      LogicalKeyboardKey.escape,
    ]) {
      await tester.sendKeyEvent(key);
    }
    expect(keys, [
      LogicalKeyboardKey.keyY,
      LogicalKeyboardKey.keyZ,
      LogicalKeyboardKey.escape,
    ]);
    await tester.tap(find.byIcon(Icons.help_outline));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Controls'), findsWidgets);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Controls'), findsNothing);
    expect(keys.length, 3);
  });

  testWidgets('help exposes descendants and an actionable close', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(Plot(spec: _spec())));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.help_outline));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Move the view')), findsWidgets);
    final close = find.bySemanticsLabel('Close');
    expect(close, findsOneWidget);
    final node = tester.getSemantics(close);
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(find.text('Controls'), findsNothing);
    handle.dispose();
  });

  testWidgets('POI detail close has a semantic action', (tester) async {
    final semantics = tester.ensureSemantics();
    var dismissed = false;
    await tester.pumpWidget(
      _app(
        PoiDetailCard(
          view: PlotRenderContext(
            ResolvedConfig(),
            const PanZoom(),
            const Size(400, 300),
          ),
          poi: PoiHit(
            point: const SampledPoint(
              x: 0,
              y: 0,
              valid: true,
              poiKind: PoiKind.root,
            ),
            series: FunctionSeries(expression: 'x'),
          ),
          onDismiss: () => dismissed = true,
        ),
      ),
    );
    final node = tester.getSemantics(find.bySemanticsLabel('Close'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    node.owner!.performAction(node.id, SemanticsAction.tap);
    expect(dismissed, isTrue);
    semantics.dispose();
  });

  testWidgets('fullscreen follows host sampler changes', (tester) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    final a = _Sampler(), b = _Sampler();
    Widget build(PlotSampler sampler) =>
        _app(Plot(spec: _spec(), controller: controller, sampler: sampler));
    await tester.pumpWidget(build(a));
    await tester.pumpAndSettle();
    controller.toggleFullscreen();
    await tester.pumpAndSettle();
    final allPlots = find.byType(Plot, skipOffstage: false);
    expect(allPlots, findsNWidgets(2));
    expect(tester.widgetList<Plot>(allPlots).last.sampler, same(a));
    await tester.pumpWidget(build(b));
    await tester.pumpAndSettle();
    expect(allPlots, findsNWidgets(2));
    expect(tester.widgetList<Plot>(allPlots).last.sampler, same(b));
  });

  testWidgets('probe is text sized inside actual Plot stack', (tester) async {
    await tester.pumpWidget(
      _app(
        Plot(
          spec: _spec(),
          overlays: [ProbeOverlay(labelBuilder: (_, x, y) => 'Probe label')],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(180, 140));
    await mouse.moveTo(const Offset(181, 140));
    await tester.pump();
    final text = find.text('Probe label');
    expect(text, findsOneWidget);
    final textBox = tester.getSize(text);
    expect(textBox.width, lessThan(200));
    expect(tester.getRect(text).right, lessThanOrEqualTo(400));
  });

  testWidgets('custom dock is visible even with default interaction disabled', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        Plot(
          spec: _spec(),
          interaction: PlotInteraction.none,
          dockItems: [
            PlotDockButton(
              icon: Icons.star,
              tooltip: 'Custom',
              onPressed: () => taps++,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star), findsOneWidget);
    await tester.tap(find.byIcon(Icons.star));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('unbounded zoom dock can zoom past nominal maximum', (
    tester,
  ) async {
    final controller = PlotController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Plot(
          spec: _spec(),
          viewport: _bounds,
          controller: controller,
          interaction: const PlotInteraction(maxZoom: 2, unboundedZoom: true),
          initialPanZoom: const PanZoom(zoom: 2),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(controller.panZoom.zoom, greaterThan(2));
  });
}
