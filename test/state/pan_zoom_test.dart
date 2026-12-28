import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/state/viewport_manager.dart';

/// Records every [PlotSampleRequest] it receives and returns a minimal
/// empty [PlotFrame] wrapped in a [SynchronousFuture] so the in-build
/// sync-sample path is exercised.
class _TrackingSampler implements PlotSampler {
  final List<PlotSampleRequest> requests = [];

  @override
  Future<PlotFrame> sample(PlotSampleRequest request) {
    requests.add(request);
    return SynchronousFuture<PlotFrame>(
      PlotFrame(revision: request.revision, series: const []),
    );
  }
}

/// Ponytail: small helper to pluck the [StaticPlotPainter] out of the
/// most recent frame. Mirrors the pattern used in the autoFit test
/// above so we can read the resolved viewport the painter will draw.
StaticPlotPainter _staticPainter(WidgetTester tester) {
  final customPaintFinder = find.byType(CustomPaint);
  final customPaint = tester
      .widgetList<CustomPaint>(customPaintFinder)
      .firstWhere((w) => w.painter is StaticPlotPainter);
  return customPaint.painter as StaticPlotPainter;
}

void main() {
  group('CoordinateMapper Clamping', () {
    test('clamp correctly clamps panX and panY', () {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
      );

      const viewportTooFar = PanZoom(zoom: 1.0, panX: 50.0, panY: -40.0);
      final clamped = PanZoom.clamp(viewportTooFar, config);

      expect(clamped.panX, equals(30.0));
      expect(clamped.panY, equals(-30.0));
    });
  });

  group('ViewportManager log-scale warnings', () {
    test('updateConfig warns on logX with non-positive xMin', () {
      final messages = <String>[];
      final original = debugPrint;
      debugPrint = (msg, {wrapWidth}) {
        messages.add(msg.toString());
      };
      addTearDown(() {
        debugPrint = original;
      });
      final manager = ViewportManager(
        config: ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 0.0,
            xMax: 10.0,
            yMin: 1.0,
            yMax: 5.0,
          ),
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        ),
      );
      manager.updateConfig(
        ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 0.0,
            xMax: 10.0,
            yMin: 1.0,
            yMax: 5.0,
          ),
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        ),
      );
      expect(
        messages.any((m) => m.contains('logarithmic X scale')),
        isTrue,
        reason: 'expected logX warning in: $messages',
      );
      manager.dispose();
    });

    test('updateConfig warns on logY with non-positive yMin', () {
      final messages = <String>[];
      final original = debugPrint;
      debugPrint = (msg, {wrapWidth}) {
        messages.add(msg.toString());
      };
      addTearDown(() {
        debugPrint = original;
      });
      final manager = ViewportManager(
        config: ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 1.0,
            xMax: 5.0,
            yMin: 0.0,
            yMax: 10.0,
          ),
          scale: const ScaleSpec(yScale: ScaleType.logarithmic),
        ),
      );
      manager.updateConfig(
        ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 1.0,
            xMax: 5.0,
            yMin: 0.0,
            yMax: 10.0,
          ),
          scale: const ScaleSpec(yScale: ScaleType.logarithmic),
        ),
      );
      expect(
        messages.any((m) => m.contains('logarithmic Y scale')),
        isTrue,
        reason: 'expected logY warning in: $messages',
      );
      manager.dispose();
    });

    test('updateConfig is silent when log scale has positive bounds', () {
      final messages = <String>[];
      final original = debugPrint;
      debugPrint = (msg, {wrapWidth}) {
        messages.add(msg.toString());
      };
      addTearDown(() {
        debugPrint = original;
      });
      final manager = ViewportManager(
        config: ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 1.0,
            xMax: 10.0,
            yMin: 1.0,
            yMax: 10.0,
          ),
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        ),
      );
      manager.updateConfig(
        ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 1.0,
            xMax: 10.0,
            yMin: 1.0,
            yMax: 10.0,
          ),
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        ),
      );
      expect(messages.any((m) => m.contains('logarithmic X scale')), isFalse);
      manager.dispose();
    });
  });

  group('Sync sample on viewport change', () {
    testWidgets(
      'SyncExpressionSampler resamples within the same build that observes '
      'the new viewport (no stale-data frame)',
      (WidgetTester tester) async {
        final tracking = _TrackingSampler();
        final controller = PlotController();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 300,
                child: Plot(
                  spec: PlotSpec(
                    series: [FunctionSeries(expression: 'sin(x)')],
                  ),
                  viewport: const ViewportSpec(
                    xMin: -10,
                    xMax: 10,
                    yMin: -2,
                    yMax: 2,
                  ),
                  sampler: tracking,
                  theme: PlotTheme.light(),
                  controller: controller,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final initialCount = tracking.requests.length;
        expect(initialCount, greaterThan(0));

        // Zoom out so the new viewport is wider than the old.
        // Use setViewport (sync) rather than zoomOut (animated) so the
        // change lands in a single frame — we want to prove the sample
        // is taken in the same build, not after an animation.
        controller.mutatePanZoom((vp) => vp.copyWith(zoom: 2.0));
        await tester.pump();

        // The post-zoom sample should already have been taken during this
        // same pump — i.e. the sampler saw the new viewport before the
        // frame was painted, with no post-frame gap.
        final lastRequest = tracking.requests.last;
        expect(
          lastRequest.panZoom.zoom,
          greaterThan(tracking.requests[initialCount - 1].panZoom.zoom),
          reason: 'last sample must reflect the zoomed-out viewport',
        );
      },
    );

    testWidgets(
      'panning alone (no zoom change) does not change the sample width — '
      'only shifts the sampled range',
      (WidgetTester tester) async {
        final tracking = _TrackingSampler();
        final controller = PlotController();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 300,
                child: Plot(
                  spec: PlotSpec(
                    series: [FunctionSeries(expression: 'sin(x)')],
                  ),
                  viewport: const ViewportSpec(
                    xMin: -10,
                    xMax: 10,
                    yMin: -2,
                    yMax: 2,
                  ),
                  sampler: tracking,
                  theme: PlotTheme.light(),
                  controller: controller,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final initialCount = tracking.requests.length;

        // Pan right by 5 (no zoom change).
        controller.mutatePanZoom((vp) => vp.copyWith(panX: 5.0));
        await tester.pump();

        final beforePan = tracking.requests[initialCount - 1];
        final afterPan = tracking.requests.last;
        // The function sampler is keyed on the visible xRange. After a
        // pure pan, the width of xRange is unchanged (still 20 units in
        // the default viewport) — only its min/max shift.
        expect(
          afterPan.panZoom.panX,
          greaterThan(beforePan.panZoom.panX),
          reason: 'sample must see the new panX',
        );
        expect(
          afterPan.panZoom.zoom,
          equals(beforePan.panZoom.zoom),
          reason: 'pure pan must not change the zoom level',
        );
      },
    );

    testWidgets(
      'with autoFit on, panning does not re-derive the fitted viewport — '
      'the user\'s pan is preserved exactly (regression: function-series '
      'pan was silently growing the visible range)',
      (WidgetTester tester) async {
        final tracking = _TrackingSampler();
        final controller = PlotController();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 300,
                child: Plot(
                  spec: PlotSpec(
                    series: [FunctionSeries(expression: 'sin(x)')],
                  ),
                  // autoFit: true is the default; include it explicitly
                  // so the test reads as "this is the autoFit case".
                  viewport: const ViewportSpec(
                    xMin: -10,
                    xMax: 10,
                    yMin: -2,
                    yMax: 2,
                  ),
                  sampler: tracking,
                  theme: PlotTheme.light(),
                  controller: controller,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final painter1 = _staticPainter(tester);
        // The fitted viewport is captured in painter.config.viewport
        // (the base viewport before pan/zoom).
        final fittedXMin = painter1.config.viewport.xMin;
        final fittedXMax = painter1.config.viewport.xMax;
        final fittedWidth = fittedXMax - fittedXMin;
        expect(painter1.panZoom.panX, equals(0.0));

        // Pan right by 3. The fitted viewport must NOT be re-derived
        // and re-applied — the user pan is the source of truth now.
        controller.mutatePanZoom((vp) => vp.copyWith(panX: 3.0));
        await tester.pump();
        final painter2 = _staticPainter(tester);

        // The base viewport is still the fitted one — autoFit must not
        // re-derive and overwrite it.
        expect(
          painter2.config.viewport.xMax - painter2.config.viewport.xMin,
          closeTo(fittedWidth, 1e-6),
          reason:
              'after pan, the fitted width must be unchanged '
              '(was growing due to autoFit re-applying with padding)',
        );
        // And the user's pan landed in the PanZoom the painter
        // receives, so the visible range is exactly the fitted range
        // shifted by 3 units.
        expect(painter2.panZoom.panX, equals(3.0));
        final visibleXMin =
            painter2.config.viewport.xMin + painter2.panZoom.panX;
        expect(visibleXMin - fittedXMin, closeTo(3.0, 1e-6));
      },
    );
  });
}
