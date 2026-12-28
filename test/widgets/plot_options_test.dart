import 'dart:async';
import 'dart:math';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/axes/tick_label_format.dart';
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';
import 'package:plotter/src/state/viewport_manager.dart';

PlotFrame sampledFrame(
  List<PlotSeries> series, {
  ResolvedConfig? config,
  PanZoom panZoom = const PanZoom(),
  Size size = const Size(400, 300),
  ExpressionParser? parser,
  CurveCacheHolder? holder,
}) {
  final effectiveConfig = config ?? ResolvedConfig();
  final effectiveParser = parser ?? MathParser();
  final h = holder ?? CurveCacheHolder();
  final ctx = PlotRenderContext(effectiveConfig, panZoom, size);
  return PlotFrame(
    revision: 0,
    series: [
      for (final item in series)
        sampledSeries(item, ctx, effectiveParser, holder: h),
    ],
  );
}

SampledSeries sampledSeries(
  PlotSeries series,
  PlotRenderContext ctx,
  ExpressionParser parser, {
  CurveCacheHolder? holder,
}) {
  final h = holder ?? CurveCacheHolder();
  return switch (series) {
    FunctionSeries() => SampledCurveSeries(
      series,
      CurveSampling.sampleFunction(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: h,
      ),
    ),
    ParametricSeries() => SampledCurveSeries(
      series,
      CurveSampling.sampleParametric(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: h,
      ),
    ),
    PolarSeries(:final rExpressions) when rExpressions != null =>
      SampledCurveSeries(
        series,
        CurveSampling.samplePolar(
          ctx,
          series,
          parser,
          PlotParameters.empty,
          holder: h,
        ),
      ),
    _ => SampledRawSeries(series),
  };
}

/// Sampler stub whose every frame carries a fixed fitted viewport, so
/// tests can observe whether the Plot widget applied it.
class _FittedViewportSampler implements PlotSampler {
  _FittedViewportSampler({this.panX = 0.0});

  final double panX;

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) => SynchronousFuture(
    PlotFrame(
      revision: request.revision,
      series: const [],
      fittedViewport: ViewportSpec(xMin: panX - 5, xMax: panX + 5),
    ),
  );
}

/// Sampler stub that only delivers its fitted viewport when the test
/// completes the future, so the window BETWEEN a sampler swap and the
/// new frame's arrival is observable.
class _DeferredFittedSampler implements PlotSampler {
  _DeferredFittedSampler(this.panX);

  final double panX;

  final Completer<PlotFrame> _completer = Completer<PlotFrame>();
  int? _revision;

  void deliver() {
    _completer.complete(
      PlotFrame(
        revision: _revision!,
        series: const [],
        fittedViewport: ViewportSpec(xMin: panX - 5, xMax: panX + 5),
      ),
    );
  }

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    _revision = request.revision;
    return _completer.future;
  }
}

void main() {
  group('Advanced Plot Configurations', () {
    test('Logarithmic scaling maps values correctly', () {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: 1.0,
          xMax: 1000.0,
          yMin: -10.0,
          yMax: 10.0,
        ),
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
      );
      const size = Size(300, 200);
      const viewport = PanZoom();
      final ctx = PlotRenderContext(config, viewport, size);

      final canvasX = ctx.mapX(10.0);
      expect(canvasX, closeTo(100.0, 1e-5));

      final worldX = ctx.unmapX(100.0);
      expect(worldX, closeTo(10.0, 1e-5));
    });

    test('DateTime formatting is accurate across spacing spans', () {
      final double timestamp = 1716800000000.0;

      final yr = formatTickValue(timestamp, 31536000000.0, AxisType.dateTime);
      expect(yr, equals('2024'));

      final mth = formatTickValue(timestamp, 2592000000.0, AxisType.dateTime);
      expect(mth, equals('2024-05'));

      final dy = formatTickValue(timestamp, 86400000.0, AxisType.dateTime);
      expect(dy, equals('05-27'));
    });

    testWidgets('Auto-fitting scans active series bounds on load', (
      WidgetTester tester,
    ) async {
      final series = [
        PolarSeries.points(
          points: [const Point(0.0, 5.0), const Point(pi / 2, 10.0)],
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: series),
              theme: PlotTheme.light(),
              viewport: const ViewportSpec(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final customPaintFinder = find.byType(CustomPaint);
      final customPaint = tester
          .widgetList<CustomPaint>(customPaintFinder)
          .firstWhere((w) => w.painter is StaticPlotPainter);
      final painter = customPaint.painter as StaticPlotPainter;

      expect(painter.config.viewport.xMin, closeTo(-0.5, 0.05));
      expect(painter.config.viewport.xMax, closeTo(5.5, 0.05));
    });

    testWidgets('Auto-fitting updates when series changes', (
      WidgetTester tester,
    ) async {
      final firstSeries = [
        PolarSeries.points(
          points: [const Point(0.0, 5.0), const Point(pi / 2, 10.0)],
        ),
      ];
      final secondSeries = [
        PolarSeries.points(
          points: [const Point(0.0, 100.0), const Point(pi / 2, 110.0)],
        ),
      ];

      Widget buildPlot(List<PlotSeries> series) {
        return MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: series),
              theme: PlotTheme.light(),
              viewport: const ViewportSpec(),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildPlot(firstSeries));
      await tester.pumpWidget(buildPlot(secondSeries));
      await tester.pump();

      final customPaintFinder = find.byType(CustomPaint);
      final customPaint = tester
          .widgetList<CustomPaint>(customPaintFinder)
          .firstWhere((w) => w.painter is StaticPlotPainter);
      final painter = customPaint.painter as StaticPlotPainter;

      expect(painter.config.viewport.xMin, closeTo(-10.0, 0.05));
      expect(painter.config.viewport.xMax, closeTo(110.0, 0.05));
    });

    testWidgets('Swapping the sampler refits on the new frame without '
        'regressing the viewport in between', (WidgetTester tester) async {
      // Consumers that replace a scope-bound sampler at runtime (e.g.
      // after an engine parser-generation promotion) rely on this. Two
      // invariants:
      // 1. The new sampler's fittedViewport applies once it arrives,
      //    even though autoFit already ran for the previous sampler.
      // 2. Until then, the painted viewport stays at the OLD fit — a
      //    regression to the base bounds here would repaint the stale
      //    frame against them ("series shrink, then grow back" flash).
      Widget build(PlotSampler sampler) => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 300,
            child: Plot(
              spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              theme: PlotTheme.light(),
              sampler: sampler,
            ),
          ),
        ),
      );

      double paintedXMin() {
        final customPaint = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .firstWhere((w) => w.painter is StaticPlotPainter);
        return (customPaint.painter as StaticPlotPainter).config.viewport.xMin;
      }

      await tester.pumpWidget(build(_FittedViewportSampler(panX: 100)));
      await tester.pump();
      await tester.pump();
      // Fitted bounds are [panX-5, panX+5].
      expect(paintedXMin(), closeTo(95, 0.01));

      // Swap to a deferred sampler; its frame has NOT arrived yet.
      final deferred = _DeferredFittedSampler(-50);
      await tester.pumpWidget(build(deferred));
      await tester.pump();
      await tester.pump();
      expect(
        paintedXMin(),
        closeTo(95, 0.01),
        reason:
            'the old fit must stay painted until the new frame lands; '
            'a base-bounds paint here is the shrink-then-grow flash',
      );

      // A consumer-side publish while the frame is in flight (any
      // config-affecting didUpdateWidget) must not use the reset path:
      // with the refit armed by clearing _autoFitApplied, the
      // fitted-viewport preservation guard used to be disabled here and
      // the stale frame repainted against the BASE bounds.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
                theme: PlotTheme.light(),
                grid: const CartesianGrid(showMinor: true),
                sampler: deferred,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        paintedXMin(),
        closeTo(95, 0.01),
        reason:
            'an in-flight-window publish must preserve the fitted '
            'viewport instead of resetting to the base bounds',
      );

      deferred.deliver();
      await tester.pump();
      await tester.pump();
      expect(
        paintedXMin(),
        closeTo(-55, 0.01),
        reason:
            'the swapped-in sampler is a new data source; its fitted '
            'viewport must apply even though autoFit already ran once',
      );
    });

    testWidgets(
      'Zoom-to-rect uses the full plot canvas for coordinate mapping',
      (WidgetTester tester) async {
        final viewportManager = ViewportManager(
          config: ResolvedConfig(
            viewport: ViewportSpec(
              xMin: -10.0,
              xMax: 10.0,
              yMin: -10.0,
              yMax: 10.0,
              lockAspectRatio: false,
            ),
            interaction: PlotInteraction(
              enablePan: true,
              enableZoom: true,
              enableZoomToRect: true,
            ),
          ),
        );
        viewportManager.attach(tester);
        final handler = InteractionHandler.local(viewportManager);

        handler.onSelectionStart(const Offset(100, 75), const Size(400, 300));
        handler.onSelectionUpdate(const Offset(300, 225));
        handler.onSelectionEnd();
        await tester.pumpAndSettle();

        expect(viewportManager.panZoom.zoom, closeTo(2.0, 0.01));
        expect(viewportManager.panZoom.panX, closeTo(0.0, 0.01));
        expect(viewportManager.panZoom.panY, closeTo(0.0, 0.01));
        viewportManager.dispose();
      },
    );

    testWidgets(
      'gestureStartViewport preserves viewport state during panning',
      (WidgetTester tester) async {
        final viewportManager = ViewportManager(
          config: ResolvedConfig(
            viewport: ViewportSpec(
              xMin: -10.0,
              xMax: 10.0,
              yMin: -10.0,
              yMax: 10.0,
            ),
            interaction: PlotInteraction(enablePan: true, enableZoom: true),
          ),
        );
        viewportManager.attach(tester);
        final handler = InteractionHandler.local(viewportManager);

        expect(handler.gestureStartViewport, isNull);

        handler.onScaleStart(
          ScaleStartDetails(localFocalPoint: const Offset(100, 100)),
          const Size(400, 300),
        );

        final startVp = handler.gestureStartViewport;
        expect(startVp, isNotNull);
        expect(startVp!.zoom, equals(viewportManager.panZoom.zoom));
        expect(startVp.panX, equals(viewportManager.panZoom.panX));
        expect(startVp.panY, equals(viewportManager.panZoom.panY));

        handler.onScaleUpdate(
          ScaleUpdateDetails(localFocalPoint: const Offset(180, 140)),
          const Size(400, 300),
          sampledFrame([FunctionSeries(expression: 'x')]),
        );

        // Current viewport manager viewport has updated (panned)
        expect(viewportManager.panZoom.panX, isNot(equals(startVp.panX)));

        // But gestureStartViewport stays fixed to the initial viewport state
        expect(handler.gestureStartViewport!.panX, equals(startVp.panX));

        handler.onScaleEnd();
        expect(handler.gestureStartViewport, isNull);

        viewportManager.dispose();
      },
    );

    testWidgets(
      'StaticPlotPainter receives seriesViewport during panning when deferSeriesUpdateDuringPan is true',
      (WidgetTester tester) async {
        final series = [FunctionSeries(expression: 'x')];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Plot(
                spec: PlotSpec(series: series),
                interaction: const PlotInteraction(
                  enablePan: true,
                  deferSeriesUpdateDuringPan: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Start panning
        final gesture = await tester.startGesture(const Offset(200, 150));
        await gesture.moveBy(const Offset(50, 0));
        await tester.pump();

        final customPaintFinder = find.byType(CustomPaint);
        final customPaint = tester
            .widgetList<CustomPaint>(customPaintFinder)
            .firstWhere((w) => w.painter is StaticPlotPainter);
        final painter = customPaint.painter as StaticPlotPainter;

        expect(painter.seriesViewport, isNotNull);
        expect(painter.seriesViewport!.panX, equals(0.0)); // original pan

        await gesture.up();
        await tester.pumpAndSettle();

        final customPaint2 = tester
            .widgetList<CustomPaint>(customPaintFinder)
            .firstWhere((w) => w.painter is StaticPlotPainter);
        final painter2 = customPaint2.painter as StaticPlotPainter;
        expect(painter2.seriesViewport, isNull);
      },
    );

    testWidgets('Crosshair follows the focal point while panning', (
      WidgetTester tester,
    ) async {
      final viewportManager = ViewportManager(
        config: ResolvedConfig(
          viewport: ViewportSpec(
            xMin: -10.0,
            xMax: 10.0,
            yMin: -10.0,
            yMax: 10.0,
          ),
          interaction: PlotInteraction(
            enablePan: true,
            enableZoom: true,
            enableCrosshair: true,
            enableSnapToCurve: false,
          ),
        ),
      );
      viewportManager.attach(tester);
      final handler = InteractionHandler.local(viewportManager);

      handler.onScaleStart(
        ScaleStartDetails(localFocalPoint: const Offset(100, 100)),
        const Size(400, 300),
      );
      handler.onScaleUpdate(
        ScaleUpdateDetails(localFocalPoint: const Offset(180, 140)),
        const Size(400, 300),
        sampledFrame([FunctionSeries(expression: 'x')]),
      );

      expect(handler.mousePosition, equals(const Offset(180, 140)));
      expect(handler.effectiveCrosshair, equals(const Offset(180, 140)));
      expect(handler.isMouseOver, isTrue);

      viewportManager.dispose();
    });

    testWidgets('Double-tap resets the view state', (
      WidgetTester tester,
    ) async {
      final series = [FunctionSeries(expression: 'x')];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: series),
              theme: PlotTheme.light(),
            ),
          ),
        ),
      );

      final plotterFinder = find.byType(Plot);
      await tester.tap(plotterFinder);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(plotterFinder);
      await tester.pumpAndSettle();

      final customPaintFinder = find.byType(CustomPaint);
      final customPaint = tester
          .widgetList<CustomPaint>(customPaintFinder)
          .firstWhere((w) => w.painter is StaticPlotPainter);
      final painter = customPaint.painter as StaticPlotPainter;

      expect(painter.panZoom.zoom, equals(1.0));
      expect(painter.panZoom.panX, equals(0.0));
      expect(painter.panZoom.panY, equals(0.0));
    });

    testWidgets('Hover is ignored when crosshair and snapping are disabled', (
      WidgetTester tester,
    ) async {
      final series = [FunctionSeries(expression: 'x^2')];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Plot(
              spec: PlotSpec(series: series),
              theme: PlotTheme.light(),
              interaction: const PlotInteraction(
                enableCrosshair: false,
                enableSnapToCurve: false,
              ),
            ),
          ),
        ),
      );

      final customPaintFinder = find.byType(CustomPaint);
      tester
          .widgetList<CustomPaint>(customPaintFinder)
          .firstWhere((w) => w.painter is StaticPlotPainter);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer();
      await gesture.moveTo(tester.getCenter(find.byType(Plot)));
      await tester.pump();
      await gesture.removePointer();
      await tester.pump();

      final hoveredCustomPaint = tester
          .widgetList<CustomPaint>(customPaintFinder)
          .firstWhere((w) => w.painter is InteractiveOverlayPainter);
      final hoveredPainter =
          hoveredCustomPaint.painter as InteractiveOverlayPainter;

      expect(hoveredPainter.crosshairPosition, isNull);
      expect(hoveredPainter.snapResult, isNull);
    });

    testWidgets('Tap-to-select correctly selects a series and dims others', (
      WidgetTester tester,
    ) async {
      final seriesA = FunctionSeries(expression: '0', label: 'Series A');
      final seriesB = FunctionSeries(expression: '1', label: 'Series B');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                height: 300,
                child: Plot(
                  spec: PlotSpec(series: [seriesA, seriesB]),
                  theme: PlotTheme.light(),
                  interaction: const PlotInteraction(
                    enablePan: false,
                    enableZoom: false,
                  ),
                  viewport: const ViewportSpec.square(10),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.byType(GestureDetector).first);
      await tester.pumpAndSettle();

      final customPaintFinder = find.byType(CustomPaint);
      final customPaint = tester
          .widgetList<CustomPaint>(customPaintFinder)
          .firstWhere((w) => w.painter is StaticPlotPainter);
      final painter = customPaint.painter as StaticPlotPainter;

      expect(painter.selectedSeries, [seriesA]);
    });
  });
}
