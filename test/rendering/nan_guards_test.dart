import 'dart:ui' show PictureRecorder;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/guards.dart';
import 'package:plotter/src/rendering/painters/crosshair_renderer.dart';

/// Hostile configs (zero steps, NaN/Inf geometry, tiny
/// canvases) must render without throwing.
void main() {
  group('guards unit contract', () {
    test('isUsableSpacing rejects zero, negative, NaN, Inf', () {
      expect(isUsableSpacing(1.0), isTrue);
      expect(isUsableSpacing(0.0), isFalse);
      expect(isUsableSpacing(-2.0), isFalse);
      expect(isUsableSpacing(double.nan), isFalse);
      expect(isUsableSpacing(double.infinity), isFalse);
    });

    test('clampTooltip centers instead of throwing when min > max', () {
      // 200px-wide tooltip in a 100px-wide rect: clamp() would throw.
      expect(() => clampTooltip(0, 0, 100, 200), returnsNormally);
      expect(clampTooltip(0, 0, 100, 200), -50.0);
      // Normal case still clamps.
      expect(clampTooltip(1000, 0, 400, 50), 400 - 50 - 4);
      expect(clampTooltip(-100, 0, 400, 50), 4);
      // Non-finite position snaps to the near edge.
      expect(clampTooltip(double.nan, 0, 400, 50), 4);
    });

    test('isUsableZoom rejects zero, negative, NaN, Inf', () {
      expect(isUsableZoom(1.0), isTrue);
      expect(isUsableZoom(0.0), isFalse);
      expect(isUsableZoom(-1.0), isFalse);
      expect(isUsableZoom(double.nan), isFalse);
      expect(isUsableZoom(double.infinity), isFalse);
    });
  });

  group('hostile configs render without throwing', () {
    Future<void> pumpPlot(
      WidgetTester tester,
      Plot plot, {
      Size size = const Size(200, 200),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox.fromSize(size: size, child: plot),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('AxisStyle(step: 0) grid + labels', (tester) async {
      await pumpPlot(
        tester,
        Plot(
          spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
          xAxis: const AxisStyle(step: 0),
          yAxis: const AxisStyle(step: 0),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Inf point + NaN-tolerant text series', (tester) async {
      await pumpPlot(
        tester,
        Plot(
          spec: PlotSpec(
            series: [
              PointSeries(position: PlotPoint('1e308 * 10', '0')),
              TextSeries(text: 'hi', position: PlotPoint('0', '0')),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty data series', (tester) async {
      await pumpPlot(
        tester,
        Plot(
          spec: PlotSpec(series: [DataSeries(data: const [], showLines: true)]),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('log scale + polar grid', (tester) async {
      await pumpPlot(
        tester,
        Plot(
          spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
          scale: const ScaleSpec(
            xScale: ScaleType.logarithmic,
            yScale: ScaleType.logarithmic,
          ),
          grid: const PolarGrid(),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('long title on a narrow canvas', (tester) async {
      await pumpPlot(
        tester,
        Plot(
          spec: PlotSpec(
            series: [FunctionSeries(expression: 'x')],
            title: 'A very long title that cannot possibly fit in 200px width',
          ),
        ),
        size: const Size(120, 200),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('zero-size canvas renders without throwing', (tester) async {
      // Degenerate layout exercises the mapX/mapY and pan guards with
      // zero-size data rects (the NaN paths they defend).
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox.shrink(
              child: Plot(
                spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
              ),
            ),
          ),
        ),
      );
      // Fixed pumps only: a zero-size plot keeps resampling and never
      // settles. The assertion is absence of exceptions, not quiescence.
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('constructor validation', () {
    test('HeatmapSeries rejects empty colors and huge resolution', () {
      expect(
        () => HeatmapSeries(expression: 'x', colors: const []),
        throwsArgumentError,
      );
      expect(
        () => HeatmapSeries(expression: 'x', resolution: 257),
        throwsArgumentError,
      );
      expect(
        () => HeatmapSeries(expression: 'x', resolution: 256),
        returnsNormally,
      );
    });

    test('BoxPlotSeries.fromData rejects NaN position', () {
      expect(
        () => BoxPlotSeries.fromData(
          entries: const [
            (position: double.nan, values: [1.0, 2.0, 3.0]),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('NumberLineSeries.fromBounds rejects non-finite bounds', () {
      expect(
        () => NumberLineSeries.fromBounds(min: double.infinity),
        throwsArgumentError,
      );
      expect(
        () => NumberLineSeries.fromBounds(max: double.nan),
        throwsArgumentError,
      );
    });
  });

  group('clamp sanitizes garbage', () {
    test('NaN/Inf pan falls back instead of poisoning ranges', () {
      // NOTE: NaN zoom is unconstructible in debug (ctor asserts
      // zoom > 0) and sanitized by copyWith; clamp's zoom
      // sanitize is release-only defense for bypassClamp writes. NaN pan
      // has no ctor assert, so it is testable here.
      final config = ResolvedConfig();
      final clamped = PanZoom.clamp(
        const PanZoom(panX: double.nan, panY: double.infinity),
        config,
      );
      expect(clamped.zoom.isFinite, isTrue);
      // NaN pan must not survive (clamp() propagates NaN on some
      // runtimes; the sanitize below forces it finite).
      expect(clamped.panX.isFinite, isTrue);
      expect(clamped.panY.isFinite, isTrue);
    });
  });

  group('CrosshairRenderer NaN safety', () {
    test('drawCrosshair with NaN position is a no-op', () {
      final config = ResolvedConfig();
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(400, 300),
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      expect(
        () => CrosshairRenderer.drawCrosshair(
          canvas,
          ctx,
          const Offset(double.nan, double.nan),
          config,
        ),
        returnsNormally,
      );
      recorder.endRecording();
    });
  });
}
