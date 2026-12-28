// `PlotSeries.visible`: a hidden series keeps its palette slot (so hiding one
// never recolours the rest) but paints, snaps, shows POIs, lists itself in the
// legend and shapes auto-fit no more.

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/widgets/overlays/expression_legend.dart';
import 'package:plotter/src/widgets/overlays/legend_row.dart';

import '../support/fit.dart';

const _size = ui.Size(400, 400);
const _bounds = ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10);

final class _Probe extends PlotSeries {
  _Probe(String name, {super.visible}) : super(label: name);

  @override
  List<Object?> get props => baseProps;

  @override
  String defaultLabel(int index) => 'probe $index';
}

/// Records the colour each probe series was painted with.
final class _Recorder extends SeriesRenderer {
  final colors = <String, Color>{};

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    colors[sampled.source.label!] = color;
  }
}

Future<PlotFrame> _frame(List<PlotSeries> series, ResolvedConfig config) =>
    SyncExpressionSampler().sample(
      PlotSampleRequest(
        spec: PlotSpec(series: series),
        config: config,
        panZoom: const PanZoom(),
        size: _size,
        revision: 1,
      ),
    );

Future<Map<String, Color>> _paint(List<_Probe> series) async {
  final recorder = _Recorder();
  final config = ResolvedConfig(
    viewport: _bounds,
    renderers: PlotRenderers(series: {_Probe: recorder}),
  );
  final frame = await _frame(series, config);
  StaticPlotPainter(
    frame: frame,
    config: config,
    panZoom: const PanZoom(),
  ).paint(ui.Canvas(ui.PictureRecorder()), _size);
  return recorder.colors;
}

void main() {
  group('painting', () {
    test(
      'a hidden series does not paint, and the others keep their colours',
      () async {
        final shown = await _paint([_Probe('a'), _Probe('b'), _Probe('c')]);
        expect(shown.keys, ['a', 'b', 'c']);
        expect(
          shown.values.toSet(),
          hasLength(3),
          reason: 'distinct palette slots',
        );

        final hidden = await _paint([
          _Probe('a'),
          _Probe('b', visible: false),
          _Probe('c'),
        ]);
        expect(hidden.keys, ['a', 'c'], reason: 'b is not drawn');
        expect(hidden['a'], shown['a']);
        expect(
          hidden['c'],
          shown['c'],
          reason: 'c must not slide into b\'s slot',
        );
      },
    );

    test('hiding the first series does not shift the rest', () async {
      final shown = await _paint([_Probe('a'), _Probe('b'), _Probe('c')]);
      final hidden = await _paint([
        _Probe('a', visible: false),
        _Probe('b'),
        _Probe('c'),
      ]);
      expect(hidden['b'], shown['b']);
      expect(hidden['c'], shown['c']);
    });

    test('a hidden series is still part of the frame', () async {
      final config = ResolvedConfig(
        viewport: _bounds,
        renderers: PlotRenderers(series: {_Probe: _Recorder()}),
      );
      final frame = await _frame([
        _Probe('a', visible: false),
        _Probe('b'),
      ], config);
      expect(frame.series, hasLength(2), reason: 'slots are kept stable');
    });
  });

  group('interaction', () {
    final config = ResolvedConfig(viewport: _bounds);

    test('a hidden curve cannot be snapped to', () async {
      const onTheCurve = Offset(200, 200); // y = x passes the centre
      final visible = await _frame([FunctionSeries(expression: 'x')], config);
      final hidden = await _frame([
        FunctionSeries(expression: 'x', visible: false),
      ], config);
      expect(
        PlotPainterUtils.findSnapResult(
          onTheCurve,
          _size,
          visible,
          config,
          const PanZoom(),
        ),
        isNotNull,
      );
      expect(
        PlotPainterUtils.findSnapResult(
          onTheCurve,
          _size,
          hidden,
          config,
          const PanZoom(),
        ),
        isNull,
      );
    });

    test('a hidden curve has no tappable POIs', () async {
      final poiConfig = ResolvedConfig(
        viewport: _bounds,
        interaction: const PlotInteraction(poiVisibility: PoiVisibility.always),
      );
      final ctx = PlotRenderContext(poiConfig, const PanZoom(), _size);
      PoiHit? tap(PlotFrame frame, Offset position) =>
          PlotPainterUtils.findPoiHit(
            position,
            _size,
            frame,
            poiConfig,
            const PanZoom(),
          );

      final visible = await _frame([
        FunctionSeries(expression: 'x^2 - 4'),
      ], poiConfig);
      final visibleCurve = (visible.series.single as SampledCurveSeries).curve;
      final poi = visibleCurve.pois.firstWhere((p) => p.poiKind != null);
      final position = Offset(ctx.mapX(poi.x), ctx.mapY(poi.y));
      expect(tap(visible, position), isNotNull, reason: 'sanity: tappable');

      final hidden = await _frame([
        FunctionSeries(expression: 'x^2 - 4', visible: false),
      ], poiConfig);
      expect(hidden.series.single, isA<SampledHiddenSeries>());
      expect(hidden.series.single.isDefined, isFalse);
      expect(hidden.series.single.pointsOfInterest, isEmpty);
      expect(tap(hidden, position), isNull);

      // A host sampler can retain geometry on a hidden source. Even in that
      // case, hit testing must reject the actual (populated) hidden curve.
      final populatedHidden = PlotFrame(
        series: [SampledCurveSeries(hidden.series.single.source, visibleCurve)],
        revision: hidden.revision,
      );
      expect(tap(populatedHidden, position), isNull);
    });
  });

  group('auto-fit', () {
    test('a hidden series does not shape the fit', () {
      const spec = ViewportSpec();
      final near = DataSeries(data: const [Offset(0, 0), Offset(2, 3)]);
      final far = DataSeries(
        data: const [Offset(5000, 5000), Offset(9000, 9000)],
        visible: false,
      );
      final alone = fitSeries([near], window: spec);
      final withHidden = fitSeries([near, far], window: spec);
      expect(withHidden, alone);

      final shown = fitSeries([
        near,
        far.copyWith(visible: true),
      ], window: spec);
      expect(
        shown,
        isNot(alone),
        reason: 'sanity: the far series does matter when shown',
      );
    });
  });

  group('legend', () {
    Future<List<Color>> swatches(
      WidgetTester tester,
      List<FunctionSeries> series,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 400,
              child: Plot(spec: PlotSpec(series: series)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final legend = find.byType(ExpressionLegend);
      expect(legend, findsOneWidget);
      return [
        for (final row in tester.widgetList<LegendRow>(find.byType(LegendRow)))
          row.color,
      ];
    }

    testWidgets(
      'a hidden series is not listed and the rest keep their swatch',
      (tester) async {
        tester.view.physicalSize = const ui.Size(800, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        FunctionSeries f(String label, {bool visible = true}) =>
            FunctionSeries(expression: 'x', label: label, visible: visible);

        final all = await swatches(tester, [f('A'), f('B'), f('C')]);
        expect(find.text('B'), findsOneWidget);
        expect(all, hasLength(3));

        final withHidden = await swatches(tester, [
          f('A'),
          f('B', visible: false),
          f('C'),
        ]);
        expect(find.text('B'), findsNothing);
        expect(find.text('A'), findsOneWidget);
        expect(find.text('C'), findsOneWidget);
        expect(withHidden, [all[0], all[2]], reason: 'C keeps its own colour');
      },
    );
  });
}
