import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Home/Reset round-trip: fitToData applies a temporary fit without
/// moving the home bounds, and resetViewport restores them.
///
/// Uses a parser-less stub sampler so the frame-fallback path
/// ([ViewportManager.computeFitFromFrame]) is what fits — the same
/// shape as engine-backed hosts.
class _StubSampler implements PlotSampler {
  _StubSampler(this.frame);
  final PlotFrame frame;

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) async => PlotFrame(
    series: frame.series,
    revision: request.revision,
    fittedViewport: frame.fittedViewport,
    status: frame.status,
    diagnostic: frame.diagnostic,
  );
}

PlotFrame _sineFrame() {
  final points = [
    for (var i = 0; i < 200; i++)
      SampledPoint(
        x: -5.0 + 10.0 * i / 199,
        y: 3 * math.sin(-5.0 + 10.0 * i / 199),
        valid: true,
      ),
  ];
  return PlotFrame(
    revision: 0,
    series: [
      SampledCurveSeries(
        FunctionSeries(expression: '3*sin(x)'),
        SampledCurve(points, const [0]),
      ),
    ],
  );
}

const _bounds = ViewportSpec(
  xMin: -5,
  xMax: 5,
  yMin: -5,
  yMax: 5,
  // Off: aspect-lock widens the smaller-span axis to match pixels,
  // which would blur the exact-bound assertions below.
  lockAspectRatio: false,
);

Future<void> _pumpHomePlot(
  WidgetTester tester,
  PlotController controller,
  _StubSampler sampler,
) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 300,
          child: Plot(
            spec: PlotSpec(series: [FunctionSeries(expression: '3*sin(x)')]),
            viewport: _bounds,
            sampler: sampler,
            controller: controller,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('Home / Reset viewport', () {
    testWidgets('fitToData fits from the frame, reset restores bounds', (
      tester,
    ) async {
      final controller = PlotController();
      final sampler = _StubSampler(_sineFrame());
      await _pumpHomePlot(tester, controller, sampler);
      await tester.pumpAndSettle();

      // Note: renderedBounds includes sampling overscan, so assertions
      // compare against the pre-fit render, not the raw widget bounds.
      final initial = controller.renderedBounds;
      expect(initial.xMin, _bounds.xMin);
      expect(initial.yMax, _bounds.yMax);

      // Home: 3*sin peaks at ±3 — the fit must tighten Y around ±3
      // (plus padding) instead of the ±5 window.
      controller.fitToData();
      await tester.pumpAndSettle();
      final fitted = controller.renderedBounds;
      expect(fitted.yMax, lessThan(initial.yMax));
      expect(fitted.yMax, greaterThan(3.0));
      expect(fitted.yMin, lessThan(-3.0));
      // X stays anchored to the configured window.
      expect(fitted.xMin, initial.xMin);
      expect(fitted.xMax, initial.xMax);

      // Reset returns to the pre-fit render, not the fit.
      controller.resetViewport();
      await tester.pumpAndSettle();
      final restored = controller.renderedBounds;
      expect(restored.xMin, initial.xMin);
      expect(restored.xMax, initial.xMax);
      expect(restored.yMin, initial.yMin);
      expect(restored.yMax, initial.yMax);
      expect(controller.panZoom.panX, 0.0);
      expect(controller.panZoom.zoom, 1.0);
    });

    testWidgets('dock Home button fits, dock Reset restores', (tester) async {
      final controller = PlotController();
      final sampler = _StubSampler(_sineFrame());
      await _pumpHomePlot(tester, controller, sampler);
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.home), findsOneWidget);
      final beforeHome = controller.renderedBounds;
      await tester.tap(find.byIcon(Icons.home));
      // Advance past the double-tap timeout: the plot's own double-tap
      // recognizer shares the tap arena, so button taps only resolve
      // once it elapses (bare pump() never advances the fake clock).
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(
        controller.renderedBounds.yMax,
        lessThan(beforeHome.yMax),
        reason: 'Home button must fit Y to the wave',
      );

      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(controller.renderedBounds.yMax, beforeHome.yMax);
    });

    testWidgets('dock Home hidden when showFitButton is false', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
                sampler: _StubSampler(_sineFrame()),
                interaction: const PlotInteraction(showFitButton: false),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.home), findsNothing);
    });
  });
}
