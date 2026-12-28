import 'dart:math';
import 'dart:ui' show Canvas, ImageByteFormat, Picture, PictureRecorder;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/painters/crosshair_renderer.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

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

void main() {
  group('StaticPlotPainter', () {
    test('paint completes without throwing for FunctionSeries', () {
      final parser = MathParser();
      final config = ResolvedConfig(theme: PlotTheme.light());
      final viewport = const PanZoom();
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final size = const Size(400, 300);

      expect(
        () => StaticPlotPainter(
          frame: sampledFrame(
            [FunctionSeries(expression: 'sin(x)')],
            config: config,
            parser: parser,
            panZoom: viewport,
            size: size,
          ),
          config: config,
          panZoom: viewport,
        ).paint(canvas, size),
        returnsNormally,
      );
    });

    test('paint completes without throwing for ParametricSeries', () {
      final parser = MathParser();
      final config = ResolvedConfig(theme: PlotTheme.light());
      final viewport = const PanZoom();
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final size = const Size(400, 300);

      expect(
        () => StaticPlotPainter(
          frame: sampledFrame(
            [ParametricSeries(xExpression: 'cos(t)', yExpression: 'sin(t)')],
            config: config,
            parser: parser,
            panZoom: viewport,
            size: size,
          ),
          config: config,
          panZoom: viewport,
        ).paint(canvas, size),
        returnsNormally,
      );
    });

    test('paint completes with annotations', () {
      final parser = MathParser();
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        annotations: [
          VerticalLineAnnotation(x: 0, label: 'Origin'),
          HorizontalLineAnnotation(y: 5),
          PointAnnotation(x: 2, y: 3),
          TextAnnotation(x: -5, y: -5, text: 'Hello'),
        ],
      );
      final viewport = const PanZoom();
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final size = const Size(400, 300);

      expect(
        () => StaticPlotPainter(
          frame: sampledFrame(
            [FunctionSeries(expression: 'x^2')],
            config: config,
            parser: parser,
            panZoom: viewport,
            size: size,
          ),
          config: config,
          panZoom: viewport,
        ).paint(canvas, size),
        returnsNormally,
      );
    });

    test('PointAnnotation is rendered at its world coordinates', () async {
      // Render a red PointAnnotation at world (3, 2). Verify a red
      // pixel appears near the canvas position the world coordinates
      // map to, and nowhere at the world origin (which has no
      // annotation).
      final parser = MathParser();
      const size = Size(400, 300);
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        annotations: const [
          PointAnnotation(x: 3, y: 2, color: Color(0xFFFF0000)),
        ],
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final targetX = ctx.mapX(3).round();
      final targetY = ctx.mapY(2).round();
      final originX = ctx.mapX(0).round();
      final originY = ctx.mapY(0).round();

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      // Background (chrome) then annotation (series layer) — production
      // composes both painters in this order.
      ChromePlotPainter(
        config: config,
        panZoom: const PanZoom(),
      ).paint(canvas, size);
      StaticPlotPainter(
        frame: sampledFrame(
          const [],
          config: config,
          panZoom: const PanZoom(),
          size: size,
          parser: parser,
        ),
        config: config,
        panZoom: const PanZoom(),
      ).paint(canvas, size);

      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final byteData = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = byteData!.buffer.asUint8List();

      bool hasRedNear(int cx, int cy, {int radius = 8}) {
        for (int y = cy - radius; y <= cy + radius; y++) {
          for (int x = cx - radius; x <= cx + radius; x++) {
            if (x < 0 || x >= size.width.toInt()) continue;
            if (y < 0 || y >= size.height.toInt()) continue;
            final offset = (y * size.width.toInt() + x) * 4;
            final r = bytes[offset];
            final g = bytes[offset + 1];
            final b = bytes[offset + 2];
            if (r > 180 && g < 80 && b < 80) return true;
          }
        }
        return false;
      }

      expect(
        hasRedNear(originX, originY),
        isFalse,
        reason: 'no annotation at the world origin',
      );
      expect(
        hasRedNear(targetX, targetY),
        isTrue,
        reason: 'red point annotation must be visible at world (3, 2)',
      );
    });

    test('series renders above grid axes and static labels', () async {
      final parser = MathParser();
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        grid: const CartesianGrid(
          color: Colors.black,
          lineWidth: 1,
          showMinor: false,
        ),
        xAxis: const AxisStyle(color: Colors.black),
        yAxis: const AxisStyle(color: Colors.black),
        theme: PlotTheme(
          axisColor: Colors.black,
          backgroundColor: Colors.white,
        ),
      );
      final series = FunctionSeries(
        expression: '0',
        style: const SeriesStyle(color: Colors.red, lineWidth: 12),
      );
      const size = Size(400, 300);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);

      StaticPlotPainter(
        frame: sampledFrame(
          [series],
          config: config,
          parser: parser,
          size: size,
        ),
        config: config,
      ).paint(canvas, size);

      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);

      final byteData = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = byteData!.buffer.asUint8List();
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final sampleX = ctx.mapX(2).round();
      final sampleY = ctx.mapY(0).round();
      final offset = (sampleY * size.width.toInt() + sampleX) * 4;

      expect(bytes[offset], greaterThan(200));
      expect(bytes[offset + 1], lessThan(80));
      expect(bytes[offset + 2], lessThan(80));
      expect(bytes[offset + 3], equals(255));
    });

    test('axis text styles without colors inherit axis color', () async {
      final parser = MathParser();
      const axisColor = Color(0xFF000000);
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        grid: PlotGrid.none,
        xAxis: const AxisStyle(tickLabelStyle: TextStyle(fontSize: 12)),
        yAxis: const AxisStyle(tickLabelStyle: TextStyle(fontSize: 12)),
        theme: PlotTheme.light().copyWith(axisColor: axisColor),
      );
      const size = Size(400, 300);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);

      StaticPlotPainter(
        frame: sampledFrame(
          const [],
          config: config,
          parser: parser,
          size: size,
        ),
        config: config,
      ).paint(canvas, size);

      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);

      final byteData = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = byteData!.buffer.asUint8List();

      var darkPixels = 0;
      for (var i = 0; i < bytes.length; i += 4) {
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        if (r < 80 && g < 80 && b < 80) darkPixels++;
      }

      expect(
        darkPixels,
        greaterThan(0),
        reason:
            'font-size-only tickLabelStyle should still render with axis color',
      );
    });

    test(
      'right Y axis label inherits axisColor when labelStyle is absent',
      () async {
        // SecondaryAxisSpec.axisColor must drive the label color, mirroring
        // the primary axis behavior. With showLabels:false only the axis
        // line (at dataRight) and the title beside it are red, so sampling the title band detects the label color alone.
        const axisColor = Color(0xFFFF0000);
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
            lockAspectRatio: false,
          ),
          grid: PlotGrid.none,
          rightYAxis: const SecondaryAxisSpec(
            yMin: 0,
            yMax: 100,
            style: AxisStyle(
              title: 'Temp',
              color: axisColor,
              showTickLabels: false,
            ),
          ),
          theme: PlotTheme.light(),
        );
        const size = Size(400, 300);
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        ChromePlotPainter(
          config: config,
          panZoom: const PanZoom(),
        ).paint(canvas, size);

        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        addTearDown(image.dispose);
        final byteData = await image.toByteData(
          format: ImageByteFormat.rawRgba,
        );
        final bytes = byteData!.buffer.asUint8List();

        bool hasRedInRegion(int x0, int x1, int y0, int y1) {
          for (var y = y0; y <= y1; y++) {
            for (var x = x0; x <= x1; x++) {
              final offset = (y * size.width.toInt() + x) * 4;
              final r = bytes[offset];
              final g = bytes[offset + 1];
              final b = bytes[offset + 2];
              if (r > 180 && g < 80 && b < 80) return true;
            }
          }
          return false;
        }

        // The rotated title is centered vertically beside the axis line,
        // which itself covers the last two columns.
        expect(
          hasRedInRegion(320, 394, 110, 190),
          isTrue,
          reason: 'right axis title must render in axisColor (red)',
        );
      },
    );

    test(
      'right Y axis tick labels inherit axisColor when labelStyle has no color',
      () async {
        // Same bug class as the axis-title fix: when
        // SecondaryAxisSpec.labelStyle is set without a color (e.g.
        // TextStyle(fontSize: 14)), the tick labels rendered in
        // framework-default black instead of axisColor. The primary
        // axes use _withFallbackColor; the right axis didn't.
        const axisColor = Color(0xFFFF0000);
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
            lockAspectRatio: false,
          ),
          grid: PlotGrid.none,
          rightYAxis: const SecondaryAxisSpec(
            yMin: 0,
            yMax: 100,
            style: AxisStyle(
              color: axisColor,
              tickLabelStyle: TextStyle(fontSize: 14),
              showTickLabels: true,
            ),
          ),
          theme: PlotTheme.light(),
        );
        const size = Size(400, 300);
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        ChromePlotPainter(
          config: config,
          panZoom: const PanZoom(),
        ).paint(canvas, size);

        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        addTearDown(image.dispose);
        final byteData = await image.toByteData(
          format: ImageByteFormat.rawRgba,
        );
        final bytes = byteData!.buffer.asUint8List();

        // Tick labels sit at labelX ≈ 374; tick MARKS are at x=397..400.
        // Sample x=360..393 to catch tick labels but not marks/line.
        bool hasRedInRegion(int x0, int x1, int y0, int y1) {
          for (var y = y0; y <= y1; y++) {
            for (var x = x0; x <= x1; x++) {
              final offset = (y * size.width.toInt() + x) * 4;
              final r = bytes[offset];
              final g = bytes[offset + 1];
              final b = bytes[offset + 2];
              if (r > 180 && g < 80 && b < 80) return true;
            }
          }
          return false;
        }

        expect(
          hasRedInRegion(360, 393, 20, 280),
          isTrue,
          reason:
              'right axis tick labels must render in axisColor (red) '
              'even when labelStyle has no color',
        );
      },
    );

    test('CrosshairStyle.lineWidth is honored by drawCrosshair', () async {
      // CrosshairStyle.lineWidth was defined, serialized, and
      // tracked in props but never read by drawCrosshair, which
      // hardcoded strokeWidth=1.0. A thick lineWidth must produce
      // a thicker line → more non-background pixels along the
      // crosshair band than a 1px line.
      const size = Size(400, 300);
      ResolvedConfig makeConfig(double lineWidth) => ResolvedConfig(
        viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        grid: PlotGrid.none,
        interaction: const PlotInteraction(enableCrosshair: true),
        theme: PlotTheme.light().copyWith(
          crosshair: CrosshairStyle(
            color: const Color(0xFF000000),
            lineWidth: lineWidth,
            dashPattern: null,
          ),
        ),
      );

      Future<int> countCrosshairPixels(Picture picture) async {
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        addTearDown(image.dispose);
        final byteData = await image.toByteData(
          format: ImageByteFormat.rawRgba,
        );
        final bytes = byteData!.buffer.asUint8List();
        // Sample a 60px-wide band centered on the horizontal
        // crosshair line at y=150. Count dark pixels.
        var count = 0;
        for (var y = 140; y <= 160; y++) {
          for (var x = 0; x < size.width.toInt(); x++) {
            final offset = (y * size.width.toInt() + x) * 4;
            final r = bytes[offset];
            final g = bytes[offset + 1];
            final b = bytes[offset + 2];
            if (r < 80 && g < 80 && b < 80) count++;
          }
        }
        return count;
      }

      // Thin (1px) crosshair.
      final recorder1 = PictureRecorder();
      final canvas1 = Canvas(recorder1);
      canvas1.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Paint()..color = Colors.white,
      );
      final config1 = makeConfig(1.0);
      CrosshairRenderer.drawCrosshair(
        canvas1,
        PlotRenderContext(config1, const PanZoom(), size),
        const Offset(200, 150),
        config1,
      );
      final thin = await countCrosshairPixels(recorder1.endRecording());

      // Thick (6px) crosshair.
      final recorder2 = PictureRecorder();
      final canvas2 = Canvas(recorder2);
      canvas2.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Paint()..color = Colors.white,
      );
      final config2 = makeConfig(6.0);
      CrosshairRenderer.drawCrosshair(
        canvas2,
        PlotRenderContext(config2, const PanZoom(), size),
        const Offset(200, 150),
        config2,
      );
      final thick = await countCrosshairPixels(recorder2.endRecording());

      // A 6px-wide line spans roughly 6× more pixels than a 1px
      // line at the same length. Assert strict ordering with
      // margin so flake is impossible.
      expect(
        thick,
        greaterThan(thin * 3),
        reason: 'lineWidth=6 must produce a thicker line than lineWidth=1',
      );
    });

    test('shouldRepaint returns true when series change', () {
      final parser = MathParser();
      final config = ResolvedConfig(theme: PlotTheme.light());

      final painter1 = StaticPlotPainter(
        frame: sampledFrame(
          [FunctionSeries(expression: 'sin(x)')],
          config: config,
          parser: parser,
        ),
        config: config,
      );
      final painter2 = StaticPlotPainter(
        frame: sampledFrame(
          [FunctionSeries(expression: 'cos(x)')],
          config: config,
          parser: parser,
        ),
        config: config,
      );

      expect(painter2.shouldRepaint(painter1), isTrue);
    });

    test('shouldRepaint returns false when identical', () {
      final parser = MathParser();
      final config = ResolvedConfig(theme: PlotTheme.light());
      final series = [FunctionSeries(expression: 'sin(x)')];
      // Share a holder across both frames so the cache returns the
      // same CurveSampling instance; without this the per-instance
      // cache produces structurally-equal but identity-distinct
      // CurveSamplers and PlotFrame equality breaks.
      final sharedHolder = CurveCacheHolder();

      final painter1 = StaticPlotPainter(
        frame: sampledFrame(
          series,
          config: config,
          parser: parser,
          holder: sharedHolder,
        ),
        config: config,
      );
      final painter2 = StaticPlotPainter(
        frame: sampledFrame(
          series,
          config: config,
          parser: parser,
          holder: sharedHolder,
        ),
        config: config,
      );

      expect(painter2.shouldRepaint(painter1), isFalse);
    });
  });

  group('Polar Series', () {
    test('PolarSeries parses theta normalization correctly', () {
      final parser = MathParser();
      final rVal = parser.evaluate('sin(theta)', pi / 2);
      expect(rVal, closeTo(1.0, 1e-5));
    });

    test('PolarSeries equatable and creation works', () {
      final a = PolarSeries(rExpression: 'sin(theta)');
      final b = PolarSeries(rExpression: 'sin(theta)');
      expect(a, equals(b));
    });

    testWidgets('StaticPlotPainter paint completes for PolarSeries', (
      WidgetTester tester,
    ) async {
      final parser = MathParser();
      final config = ResolvedConfig(theme: PlotTheme.light());
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(400, 300);

      final painter = StaticPlotPainter(
        frame: sampledFrame(
          [PolarSeries(rExpression: '2 * (1 - cos(theta))')],
          config: config,
          parser: parser,
          size: size,
        ),
        config: config,
      );

      expect(() => painter.paint(canvas, size), returnsNormally);
    });
  });

  group('StaticPlotPainter with new configs', () {
    test('paint completes with polar grid', () {
      final parser = MathParser();
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        grid: const PolarGrid(),
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(400, 300);

      expect(
        () => StaticPlotPainter(
          frame: sampledFrame(
            [FunctionSeries(expression: 'sin(x)')],
            config: config,
            parser: parser,
            size: size,
          ),
          config: config,
        ).paint(canvas, size),
        returnsNormally,
      );
    });

    test('paint completes with minor gridlines', () {
      final parser = MathParser();
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        grid: const CartesianGrid(showMinor: true),
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(400, 300);

      expect(
        () => StaticPlotPainter(
          frame: sampledFrame(
            [FunctionSeries(expression: 'x^2')],
            config: config,
            parser: parser,
            size: size,
          ),
          config: config,
        ).paint(canvas, size),
        returnsNormally,
      );
    });

    test('paint completes with axis arrows', () {
      final parser = MathParser();
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        xAxis: const AxisStyle(arrows: ArrowDirection.both),
        yAxis: const AxisStyle(arrows: ArrowDirection.positive),
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(400, 300);

      expect(
        () => StaticPlotPainter(
          frame: sampledFrame(
            [FunctionSeries(expression: 'sin(x)')],
            config: config,
            parser: parser,
            size: size,
          ),
          config: config,
        ).paint(canvas, size),
        returnsNormally,
      );
    });

    test('paint completes with hidden axes and labels', () {
      final parser = MathParser();
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        xAxis: const AxisStyle(showSpine: false),
        yAxis: const AxisStyle(showTickLabels: false),
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(400, 300);

      expect(
        () => StaticPlotPainter(
          frame: sampledFrame(
            [FunctionSeries(expression: 'x^2')],
            config: config,
            parser: parser,
            size: size,
          ),
          config: config,
        ).paint(canvas, size),
        returnsNormally,
      );
    });

    test('paint completes with axis labels', () {
      final parser = MathParser();
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        xAxis: const AxisStyle(title: 'Time (s)'),
        yAxis: const AxisStyle(title: 'Amplitude'),
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(400, 300);

      expect(
        () => StaticPlotPainter(
          frame: sampledFrame(
            [FunctionSeries(expression: 'sin(x)')],
            config: config,
            parser: parser,
            size: size,
          ),
          config: config,
        ).paint(canvas, size),
        returnsNormally,
      );
    });

    test('paint completes with degree angle unit', () {
      final parser = MathParser();
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        scale: const ScaleSpec(angleUnit: AngleUnit.degrees),
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(400, 300);

      expect(
        () => StaticPlotPainter(
          frame: sampledFrame(
            [FunctionSeries(expression: 'sin(x)')],
            config: config,
            parser: parser,
            size: size,
          ),
          config: config,
        ).paint(canvas, size),
        returnsNormally,
      );
    });

    test('paint completes with step override', () {
      final parser = MathParser();
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        xAxis: const AxisStyle(step: 2.0),
        yAxis: const AxisStyle(step: 5.0),
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(400, 300);

      expect(
        () => StaticPlotPainter(
          frame: sampledFrame(
            [FunctionSeries(expression: 'x^2')],
            config: config,
            parser: parser,
            size: size,
          ),
          config: config,
        ).paint(canvas, size),
        returnsNormally,
      );
    });
  });

  group('Log-scale visual output', () {
    test(
      'painting a log-scale plot produces non-empty rendered pixels',
      () async {
        // Gap (test coverage gap) noted that there's no
        // test for the *rendering output* of a logarithmic plot —
        // only the warning-print path. Confirm a real paint through
        // StaticPlotPainter produces a non-empty frame when given
        // a log-scale config.
        final parser = MathParser();
        const size = Size(400, 300);
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 0.1,
            xMax: 100.0,
            yMin: 0.1,
            yMax: 10.0,
          ),
          scale: const ScaleSpec(
            xScale: ScaleType.logarithmic,
            yScale: ScaleType.logarithmic,
          ),
        );
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        StaticPlotPainter(
          frame: sampledFrame(
            [FunctionSeries(expression: 'log(x)')],
            config: config,
            parser: parser,
            size: size,
          ),
          config: config,
        ).paint(canvas, size);

        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        addTearDown(image.dispose);
        final byteData = await image.toByteData(
          format: ImageByteFormat.rawRgba,
        );
        final bytes = byteData!.buffer.asUint8List();

        // Sanity: at least some pixels are non-background. The light
        // style background is white-ish (>=240 on all channels) and
        // any line/grid pixel is darker. Count the non-background
        // pixels and require at least 50 (the grid alone covers many).
        int nonBackground = 0;
        for (int i = 0; i < bytes.length; i += 4) {
          final r = bytes[i];
          final g = bytes[i + 1];
          final b = bytes[i + 2];
          if (r < 240 || g < 240 || b < 240) nonBackground++;
        }
        expect(
          nonBackground,
          greaterThan(50),
          reason: 'log-scale plot should render grid + axis + curve',
        );
      },
    );
  });

  group('StaticPlotPainter error path', () {
    test('paint reports frame renderer errors to FlutterError', () {
      final reporter = FlutterError.onError;
      final reported = <FlutterErrorDetails>[];
      FlutterError.onError = reported.add;
      addTearDown(() {
        FlutterError.onError = reporter;
      });
      final config = ResolvedConfig();
      const size = Size(200, 200);
      final painter = StaticPlotPainter(
        frame: PlotFrame(
          revision: 0,
          series: [SampledRawSeries(FunctionSeries(expression: 'x'))],
        ),
        config: config,
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);

      expect(() => painter.paint(canvas, size), returnsNormally);
      expect(reported, isNotEmpty);
    });
  });
}
