import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import '../support/overlay.dart';

final class _CapturingChrome extends GridChromeRenderer {
  _CapturingChrome(this.onRender);

  final void Function(PlotRenderContext ctx) onRender;

  @override
  void render(Canvas canvas, PlotRenderContext context) {
    onRender(context);
  }
}

void main() {
  group('Wave A bug regression tests', () {
    testWidgets(
      'DraggablePoint.gliderOnSeries matches PlotSeries.id when id != label',
      (tester) async {
        final controller = PlotController();
        addTearDown(controller.dispose);
        var params = const PlotParameters({'px': 0.0, 'py': 0.0});
        controller.signals.parameters.addListener(() {
          params = controller.signals.parameters.value;
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 300,
                child: Plot(
                  spec: PlotSpec(
                    series: [
                      FunctionSeries(
                        id: 42,
                        label: 'different-label',
                        expression: 'x',
                      ),
                    ],
                  ),
                  viewport: const ViewportSpec(
                    xMin: -5,
                    xMax: 5,
                    yMin: -5,
                    yMax: 5,
                  ),
                  parameters: params,
                  draggablePoints: const [
                    DraggablePoint(
                      xParam: 'px',
                      yParam: 'py',
                      dragMode: DragMode.alongSeries,
                      seriesId: 42,
                    ),
                  ],
                  controller: controller,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Start on (0, 0) at canvas center (200, 150) and drag diagonally
        // (+30, -15) so the cursor ends at world (1.0, 0.5) — well within the
        // 20 px snap radius (~10.6 px perpendicular distance to y = x).
        // Without curve projection (or if seriesId matched label instead of
        // id), py and px would stay at 0; matching by id snaps onto y = x.
        final gesture = await tester.startGesture(const Offset(200, 150));
        await gesture.moveBy(const Offset(10, -5));
        await tester.pump();
        await gesture.moveBy(const Offset(10, -5));
        await tester.pump();
        await gesture.moveBy(const Offset(10, -5));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(params['px'], greaterThan(0.5));
        expect(params['py'], greaterThan(0.6));
        expect((params['py']! - params['px']!).abs(), lessThan(0.1));
      },
    );

    testWidgets(
      'SeriesTraceAnimation accepts reverse and theme and updates cleanly',
      (tester) async {
        final series = ParametricSeries(
          xExpression: 'cos(t)',
          yExpression: 'sin(t)',
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 200,
                child: SeriesTraceAnimation(
                  series: series,
                  tStart: 0,
                  tEnd: 6,
                  reverse: false,
                  theme: PlotTheme.dark(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final plot = tester.widget<Plot>(find.byType(Plot));
        expect(plot.theme, equals(PlotTheme.dark()));

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 200,
                child: SeriesTraceAnimation(
                  series: series,
                  tStart: 0,
                  tEnd: 6,
                  reverse: true,
                  theme: PlotTheme.light(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final updatedPlot = tester.widget<Plot>(find.byType(Plot));
        expect(updatedPlot.theme, equals(PlotTheme.light()));
      },
    );

    test('SeriesStyle.copyWith(showIntersections: null) preserves value without throwing', () {
      const sTrue = SeriesStyle(showIntersections: true);
      const sFalse = SeriesStyle(showIntersections: false);

      expect(sTrue.copyWith(showIntersections: null).showIntersections, isTrue);
      expect(
        sFalse.copyWith(showIntersections: null).showIntersections,
        isFalse,
      );
      expect(
        sTrue.copyWith(showIntersections: false).showIntersections,
        isFalse,
      );
    });

    test('PlotController.dispose() disposes signals.frame', () {
      final controller = PlotController();
      final frameNotifier = controller.signals.frame as ChangeNotifier;
      controller.dispose();

      expect(() => frameNotifier.addListener(() {}), throwsFlutterError);
    });

    testWidgets(
      'PoiDetailCard close button dismisses and overlay honours position',
      (tester) async {
        var dismissed = 0;
        final poiSignal = ValueNotifier<PoiHit?>(
          PoiHit(
            point: const SampledPoint(
              x: 1,
              y: 0,
              valid: true,
              poiKind: PoiKind.root,
            ),
            series: FunctionSeries(expression: 'x - 1', label: 'line'),
          ),
        );
        addTearDown(poiSignal.dispose);

        const overlay = PoiDetailCardOverlay(
          position: PlotOverlayPosition.anchored(
            alignment: Alignment.bottomRight,
            margin: EdgeInsets.all(16),
          ),
        );
        final config = ResolvedConfig(theme: PlotTheme.dark());

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 600,
                height: 400,
                child: Stack(
                  children: [
                    buildOverlay(
                      overlay,
                      config: config,
                      activePoi: poiSignal,
                      clearPoiSelection: () => dismissed++,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final cardTopLeft = tester.getTopLeft(find.byType(PoiDetailCard));
        expect(cardTopLeft.dx, greaterThan(200));
        expect(cardTopLeft.dy, greaterThan(200));

        await tester.tap(find.byIcon(Icons.close));
        expect(dismissed, 1);
      },
    );

    test('PlotRenderers.withAnnotation preserves Equatable equality', () {
      void painterA(Canvas c, PlotRenderContext ctx, PointAnnotation a) {}
      void painterB(Canvas c, PlotRenderContext ctx, PointAnnotation a) {}

      final r1 = const PlotRenderers.empty().withAnnotation<PointAnnotation>(
        painterA,
      );
      final r2 = const PlotRenderers.empty().withAnnotation<PointAnnotation>(
        painterA,
      );
      final r3 = const PlotRenderers.empty().withAnnotation<PointAnnotation>(
        painterB,
      );

      expect(r1, equals(r2));
      expect(r1.hashCode, equals(r2.hashCode));
      expect(r1, isNot(equals(r3)));
    });

    test('PlotToImage.toUiImage applies frame.fittedViewport and clamp', () async {
      PlotRenderContext? paintedCtx;
      final config = ResolvedConfig(
        viewport: const ViewportSpec(),
        interaction: const PlotInteraction(
          unboundedPan: false,
          unboundedZoom: false,
        ),
        renderers: PlotRenderers(
          chrome: {
            ChromeLayer.grid: _CapturingChrome((ctx) {
              paintedCtx = ctx;
            }),
          },
        ),
      );
      final image = await PlotToImage.toUiImage(
        spec: PlotSpec(
          series: [
            PointSeries(position: PlotPoint('1', '2')),
            PointSeries(position: PlotPoint('3', '4')),
          ],
        ),
        config: config,
        panZoom: const PanZoom(panX: 500, zoom: 1.0),
        sampler: SyncExpressionSampler(parser: MathParser()),
        size: const Size(200, 150),
      );
      addTearDown(image.dispose);

      expect(paintedCtx, isNotNull);
      // Auto-fit tightens the viewport around (1,2)..(3,4) instead of -10..10.
      expect(paintedCtx!.config.viewport.xMin, greaterThan(-5));
      expect(paintedCtx!.config.viewport.xMax, lessThan(8));
      // Unclamped panX=500 is clamped to the effective bounds.
      expect(paintedCtx!.panZoom.panX.abs(), lessThan(100));
    });
  });
}
