// Selection follows `PlotSeries.sameSeriesAs`: the same id (so an edited series
// stays selected), otherwise value equality (so rebuilding equal series every
// frame keeps the selection), and distinct ids tell identical series apart.

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/series/plot_spec.dart';
import 'package:plotter/src/widgets/overlays/legend_row.dart';

FunctionSeries _f(String expr, {Object? id, String? label}) =>
    FunctionSeries(expression: expr, id: id, label: label ?? expr);

void main() {
  group('sameSeriesAs', () {
    test('the same instance always matches', () {
      final a = _f('x');
      expect(a.sameSeriesAs(a), isTrue);
      expect(a.sameSeriesAs(null), isFalse);
    });

    test('equal ids match even when the content differs', () {
      expect(_f('x', id: 'a').sameSeriesAs(_f('x^2', id: 'a')), isTrue);
    });

    test('different ids never match, even for identical content', () {
      expect(_f('x', id: 1).sameSeriesAs(_f('x', id: 2)), isFalse);
    });

    test('an id never matches a series without one', () {
      expect(_f('x', id: 1).sameSeriesAs(_f('x')), isFalse);
      expect(_f('x').sameSeriesAs(_f('x', id: 1)), isFalse);
    });

    test('without ids it is value equality', () {
      expect(_f('x').sameSeriesAs(_f('x')), isTrue);
      expect(_f('x').sameSeriesAs(_f('x^2')), isFalse);
    });
  });

  group('duplicate ids', () {
    test('are reported by PlotSpec', () {
      final spec = PlotSpec(
        series: [_f('x', id: 1), _f('x^2', id: 2), _f('x^3', id: 1)],
      );
      expect(spec.duplicateIds, [1]);
      expect(() => debugCheckUniquePlotIds(spec), throwsFlutterError);
      expect(
        debugCheckUniquePlotIds(PlotSpec(series: [_f('x', id: 1), _f('x')])),
        isTrue,
      );
    });

    testWidgets('Plot asserts on a duplicate id in debug builds', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Plot(
            spec: PlotSpec(
              series: [
                _f('x', id: 'a'),
                _f('x^2', id: 'a'),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isFlutterError);
    });
  });

  group('POIs of the selected series', () {
    // PoiVisibility.onSelected is the default: POIs show only for the
    // selection, so losing the match hides them.
    const size = ui.Size(400, 400);
    const bounds = ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10);

    Future<PoiHit?> tapFirstPoi(
      PlotSeries inFrame,
      PlotSeries? selected,
    ) async {
      final config = ResolvedConfig(
        viewport: bounds,
        selectedSeries: [?selected],
        interaction: const PlotInteraction(
          poiVisibility: PoiVisibility.onSelected,
        ),
      );
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [inFrame]),
          config: config,
          panZoom: const PanZoom(),
          size: size,
          revision: 1,
        ),
      );
      final curve = (frame.series.single as SampledCurveSeries).curve;
      final poi = curve.pois.firstWhere((p) => p.poiKind != null);
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      return PlotPainterUtils.findPoiHit(
        Offset(ctx.mapX(poi.x), ctx.mapY(poi.y)),
        size,
        frame,
        config,
        const PanZoom(),
      );
    }

    test('stay tappable after the host rebuilds an equal series', () async {
      expect(
        await tapFirstPoi(_f('x^2 - 4'), _f('x^2 - 4')),
        isNotNull,
        reason: 'a distinct but equal instance is the selection',
      );
    });

    test('stay tappable while the selected series is being edited', () async {
      final edited = _f('x^2 - 9', id: 'a');
      final staleSelection = _f('x^2 - 4', id: 'a');
      expect(await tapFirstPoi(edited, staleSelection), isNotNull);
    });

    test('are hidden for a different series', () async {
      expect(await tapFirstPoi(_f('x^2 - 4'), _f('x^2 - 9')), isNull);
      expect(
        await tapFirstPoi(_f('x^2 - 4', id: 1), _f('x^2 - 4', id: 2)),
        isNull,
        reason: 'different ids are different series',
      );
    });
  });

  group('selection in the interactive plot', () {
    // Legend swatch colours, in order; the unselected series are dimmed, so
    // an alpha below 1 marks "not the selection".
    List<double> alphas(WidgetTester tester) => [
      for (final row in tester.widgetList<LegendRow>(find.byType(LegendRow)))
        row.color.a,
    ];

    Future<PlotController> mount(
      WidgetTester tester,
      List<PlotSeries> series, {
      PlotController? controller,
    }) async {
      final c = controller ?? PlotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 400,
              child: Plot(
                spec: PlotSpec(series: series),
                controller: c,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return c;
    }

    setUp(() {});

    testWidgets('survives rebuilding equal series as new instances', (
      tester,
    ) async {
      tester.view.physicalSize = const ui.Size(800, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final first = [_f('x'), _f('x^2')];
      final c = await mount(tester, first);
      addTearDown(c.dispose);
      c.selectSeries([first[0]]);
      await tester.pumpAndSettle();
      final before = alphas(tester);
      expect(before[0], 1.0);
      expect(before[1], lessThan(1.0), reason: 'the other series is dimmed');

      // The host rebuilds: same content, brand-new objects.
      await mount(tester, [_f('x'), _f('x^2')], controller: c);
      expect(alphas(tester), before, reason: 'selection followed by value');
    });

    testWidgets('survives editing the selected series when it has an id', (
      tester,
    ) async {
      tester.view.physicalSize = const ui.Size(800, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final first = [_f('x', id: 'a'), _f('x^2', id: 'b')];
      final c = await mount(tester, first);
      addTearDown(c.dispose);
      c.selectSeries([first[0]]);
      await tester.pumpAndSettle();
      final before = alphas(tester);

      // Edit the first expression; its id is unchanged.
      await mount(tester, [
        _f('2*x + 1', id: 'a'),
        _f('x^2', id: 'b'),
      ], controller: c);
      expect(alphas(tester), before, reason: 'still the same series');
    });

    testWidgets('ids tell identical series apart; without ids they are one', (
      tester,
    ) async {
      tester.view.physicalSize = const ui.Size(800, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final withIds = [
        _f('x', id: 1, label: 'one'),
        _f('x', id: 2, label: 'two'),
      ];
      final c = await mount(tester, withIds);
      addTearDown(c.dispose);
      c.selectSeries([withIds[0]]);
      await tester.pumpAndSettle();
      expect(alphas(tester)[0], 1.0);
      expect(
        alphas(tester)[1],
        lessThan(1.0),
        reason: 'a twin with its own id',
      );

      final bare = [_f('x', label: 'one'), _f('x', label: 'one')];
      final c2 = await mount(tester, bare);
      addTearDown(c2.dispose);
      c2.selectSeries([bare[0]]);
      await tester.pumpAndSettle();
      expect(alphas(tester), [1.0, 1.0], reason: 'identical series are one');
    });
  });
}
