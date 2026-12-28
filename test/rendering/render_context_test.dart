import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/grid/grid_renderer.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

void main() {
  group('PlotRenderContext', () {
    group('mapX', () {
      test('maps center of viewport to center of canvas', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final canvasX = ctx.mapX(0.0);
        expect(canvasX, closeTo(200.0, 1.0));
      });

      test('maps left edge of viewport to left padding edge', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
            lockAspectRatio: false,
          ),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final canvasX = ctx.mapX(-10.0);
        expect(canvasX, closeTo(0.0, 1.0));
      });

      test('respects zoom level', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
            lockAspectRatio: false,
          ),
        );
        const viewport = PanZoom(zoom: 2.0);
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final canvasXCenter = ctx.mapX(0.0);
        expect(canvasXCenter, closeTo(200.0, 1.0));

        final canvasXEdge = ctx.mapX(5.0);
        expect(canvasXEdge, closeTo(400.0, 1.0));
      });

      test('respects panX', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const viewport = PanZoom(panX: 5.0);
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final canvasX = ctx.mapX(5.0);
        expect(canvasX, closeTo(200.0, 1.0));
      });

      test('handles pad', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
          theme: PlotTheme(padding: EdgeInsets.all(20.0)),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final canvasX = ctx.mapX(0.0);
        expect(canvasX, closeTo(200.0, 1.0));
      });
    });

    group('mapY', () {
      test('maps center of viewport to center of canvas', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final canvasY = ctx.mapY(0.0);
        expect(canvasY, closeTo(150.0, 1.0));
      });

      test('maps bottom edge to top of data area (Y flipped)', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final canvasYTop = ctx.mapY(10.0);
        expect(canvasYTop, closeTo(0.0, 1.0));
      });

      test('respects panY', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const viewport = PanZoom(panY: 5.0);
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final canvasY = ctx.mapY(5.0);
        expect(canvasY, closeTo(150.0, 1.0));
      });
    });

    group('unmapX', () {
      test('round-trip with mapX', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        const worldX = 3.0;
        final canvasX = ctx.mapX(worldX);
        final recovered = ctx.unmapX(canvasX);
        expect(recovered, closeTo(worldX, 0.01));
      });
    });

    group('unmapY', () {
      test('round-trip with mapY', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        const worldY = 3.0;
        final canvasY = ctx.mapY(worldY);
        final recovered = ctx.unmapY(canvasY);
        expect(recovered, closeTo(worldY, 0.01));
      });
    });

    group('clamp', () {
      test('allows zoom within bounds', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const vp = PanZoom(zoom: 2.0);
        final clamped = PanZoom.clamp(vp, config);
        expect(clamped.zoom, equals(2.0));
      });

      test('clamps zoom to maxZoom', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
          interaction: PlotInteraction(maxZoom: 10.0),
        );
        const vp = PanZoom(zoom: 100.0);
        final clamped = PanZoom.clamp(vp, config);
        expect(clamped.zoom, equals(10.0));
      });

      test('clamps zoom to minZoom', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
          interaction: PlotInteraction(minZoom: 0.5),
        );
        const vp = PanZoom(zoom: 0.01);
        final clamped = PanZoom.clamp(vp, config);
        expect(clamped.zoom, equals(0.5));
      });

      test('clamps pan when zoom is 1.0', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const vp = PanZoom(panX: 100.0, panY: -50.0);
        final clamped = PanZoom.clamp(vp, config);
        expect(clamped.panX, lessThan(100.0));
        expect(clamped.panY, greaterThan(-50.0));
      });

      test('unboundedPan skips the pan clamp', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
          interaction: PlotInteraction(unboundedPan: true),
        );
        const vp = PanZoom(panX: 1e10, panY: -1e10);
        final clamped = PanZoom.clamp(vp, config);
        expect(clamped.panX, equals(1e10));
        expect(clamped.panY, equals(-1e10));
      });

      test('unboundedZoom skips the zoom clamp', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
          interaction: PlotInteraction(unboundedZoom: true, maxZoom: 10.0),
        );
        const vp = PanZoom(zoom: 1e6);
        final clamped = PanZoom.clamp(vp, config);
        expect(clamped.zoom, equals(1e6));
      });

      test('Log pan with non-positive xMin falls back to linear clamp', () {
        // Before the fix, the log clamp derivation called
        // math.log(xMax.clamp(-inf, kLogMax)) which leaked negative
        // values through to NaN — and `NaN < panX` is false, so the
        // clamp silently bypassed. After the fix, non-positive
        // bounds fall back to the linear clamp and panX is finite.
        final config = ResolvedConfig(
          viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -1, yMax: 1),
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        );
        const vp = PanZoom(panX: 1e6);
        final clamped = PanZoom.clamp(vp, config);
        expect(clamped.panX.isFinite, isTrue);
        // Linear clamp at xRangeSpan * 1.5 = 30.
        expect(clamped.panX, lessThanOrEqualTo(30.0));
      });

      test('Log pan with non-positive yMax also falls back', () {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 1,
            xMax: 100,
            yMin: -100,
            yMax: -10,
          ),
          scale: const ScaleSpec(yScale: ScaleType.logarithmic),
        );
        const vp = PanZoom(panY: 1e6);
        final clamped = PanZoom.clamp(vp, config);
        expect(clamped.panY.isFinite, isTrue);
        // Linear yRangeSpan = (-10) - (-100) = 90; * 1.5 = 135.
        expect(clamped.panY, lessThanOrEqualTo(135.0));
      });
    });

    group('logarithmic mapping', () {
      test('mapX with log scale', () {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 1.0,
            xMax: 1000.0,
            yMin: -10.0,
            yMax: 10.0,
            lockAspectRatio: false,
          ),
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        );
        const viewport = PanZoom();
        const size = Size(300.0, 200.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final canvasX = ctx.mapX(10.0);
        expect(canvasX, closeTo(100.0, 1.0));
      });

      test('unmapX with log scale', () {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 1.0,
            xMax: 1000.0,
            yMin: -10.0,
            yMax: 10.0,
            lockAspectRatio: false,
          ),
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        );
        const viewport = PanZoom();
        const size = Size(300.0, 200.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final worldX = ctx.unmapX(100.0);
        expect(worldX, closeTo(10.0, 0.01));
      });

      test('log scale maps clamped lower bound', () {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 0.01,
            xMax: 1000.0,
            yMin: -10.0,
            yMax: 10.0,
            lockAspectRatio: false,
          ),
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        );
        const viewport = PanZoom();
        const size = Size(300.0, 200.0);
        final ctx = PlotRenderContext(config, viewport, size);

        expect(() => ctx.mapX(0.001), returnsNormally);
      });
    });

    group('right Y-axis mapping', () {
      test('mapYForAxis uses left axis by default', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final leftY = ctx.mapYForAxis(0.0, YAxisSide.left);
        final expectedY = ctx.mapY(0.0);
        expect(leftY, equals(expectedY));
      });

      test('mapYForAxis uses right axis when configured', () {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
          ),
          rightYAxis: const SecondaryAxisSpec(yMin: 0.0, yMax: 100.0),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);
        final ctx = PlotRenderContext(config, viewport, size);

        final rightY = ctx.mapYForAxis(50.0, YAxisSide.right);
        expect(rightY, closeTo(150.0, 1.0));
      });

      test('right axis uses logarithmic projection with a log Y scale', () {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(xMin: 1, xMax: 100, yMin: 1, yMax: 100),
          scale: const ScaleSpec(yScale: ScaleType.logarithmic),
          rightYAxis: const SecondaryAxisSpec(yMin: 1, yMax: 100),
        );
        final ctx = PlotRenderContext(
          config,
          const PanZoom(),
          const Size(400, 300),
        );

        expect(ctx.mapYForAxis(10, YAxisSide.right), closeTo(150, 1));
        expect(ctx.unmapYForAxis(150, YAxisSide.right), closeTo(10, 0.01));
      });
    });

    group('logarithmic visible ranges', () {
      test('reported ranges match the mapped zoomed and panned viewport', () {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 0.1,
            xMax: 100,
            yMin: 0.1,
            yMax: 100,
          ),
          scale: const ScaleSpec(
            xScale: ScaleType.logarithmic,
            yScale: ScaleType.logarithmic,
          ),
        );
        const size = Size(400, 300);
        final ctx = PlotRenderContext(
          config,
          const PanZoom(zoom: 2, panX: 0.5, panY: -0.25),
          size,
        );

        expect(ctx.xRange.min, closeTo(ctx.unmapX(ctx.dataRect.left), 1e-9));
        expect(ctx.xRange.max, closeTo(ctx.unmapX(ctx.dataRect.right), 1e-9));
        expect(ctx.yRange.min, closeTo(ctx.unmapY(ctx.dataRect.bottom), 1e-9));
        expect(ctx.yRange.max, closeTo(ctx.unmapY(ctx.dataRect.top), 1e-9));
      });
    });

    group('create', () {
      test('creates render context with correct data rect', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
          theme: PlotTheme(padding: EdgeInsets.all(20.0)),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);

        final ctx = PlotRenderContext(config, viewport, size);
        expect(ctx.size, equals(size));
        expect(ctx.config, equals(config));
        expect(ctx.panZoom, equals(viewport));
        expect(ctx.dataRect.left, equals(20.0));
        expect(ctx.dataRect.top, equals(20.0));
        expect(ctx.dataRect.right, equals(380.0));
        expect(ctx.dataRect.bottom, equals(280.0));
      });

      test('creates render context with no padding', () {
        final config = ResolvedConfig(
          viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
        );
        const viewport = PanZoom();
        const size = Size(400.0, 300.0);

        final ctx = PlotRenderContext(config, viewport, size);
        expect(ctx.dataRect.left, equals(0.0));
        expect(ctx.dataRect.top, equals(0.0));
        expect(ctx.dataRect.right, equals(400.0));
        expect(ctx.dataRect.bottom, equals(300.0));
      });
    });
  });

  group('CurveSampling', () {
    test('function cache invalidates when Y viewport changes', () {
      final parser = MathParser();
      final series = FunctionSeries(expression: 'x');
      const size = Size(400.0, 300.0);
      const viewport = PanZoom();

      final firstCtx = PlotRenderContext(
        ResolvedConfig(
          viewport: ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
            lockAspectRatio: false,
          ),
        ),
        viewport,
        size,
      );
      final holder = CurveCacheHolder();
      CurveSampling.sampleFunction(
        firstCtx,
        series,
        parser,
        PlotParameters.empty,
        holder: holder,
      );

      final secondCtx = PlotRenderContext(
        ResolvedConfig(
          viewport: ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -20,
            yMax: 20,
            lockAspectRatio: false,
          ),
        ),
        viewport,
        size,
      );
      final sampler = CurveSampling.sampleFunction(
        secondCtx,
        series,
        parser,
        PlotParameters.empty,
        holder: holder,
      );
      final nearest = sampler.findNearest(
        Offset(secondCtx.mapX(10), 75),
        secondCtx,
        YAxisSide.left,
      );

      expect(nearest, isNotNull);
      expect(nearest!.x, closeTo(10.0, 0.1));
      expect(
        secondCtx.mapYForAxis(nearest.y, YAxisSide.left),
        closeTo(75.0, 1.0),
      );
    });

    test('per-instance cache holder isolates curves across parsers', () {
      // Two samplers with their own holders cannot evict each other.
      final samplerA = SyncExpressionSampler();
      final samplerB = SyncExpressionSampler();
      const size = Size(400.0, 300.0);
      final config = ResolvedConfig(
        viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final series = FunctionSeries(expression: 'x');
      CurveSampling.sampleFunction(
        ctx,
        series,
        samplerA.parser,
        PlotParameters.empty,
        holder: samplerA.cacheHolder,
      );
      expect(samplerA.cacheHolder.functionCache, hasLength(1));
      expect(
        samplerB.cacheHolder.functionCache,
        isEmpty,
        reason: 'a second sampler must not share the first sampler cache',
      );
    });

    test('unreferenced animation parameters reuse a function curve', () {
      final sampler = SyncExpressionSampler();
      final ctx = PlotRenderContext(
        ResolvedConfig(
          viewport: ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
        ),
        const PanZoom(),
        const Size(400, 300),
      );
      final series = FunctionSeries(expression: 'sin(x)');

      CurveSampling.sampleFunction(
        ctx,
        series,
        sampler.parser,
        const PlotParameters({'T': 0}),
        holder: sampler.cacheHolder,
      );
      CurveSampling.sampleFunction(
        ctx,
        series,
        sampler.parser,
        const PlotParameters({'T': 1}),
        holder: sampler.cacheHolder,
      );

      expect(sampler.cacheHolder.functionCache, hasLength(1));
    });

    test('referenced animation parameters invalidate a function curve', () {
      final sampler = SyncExpressionSampler();
      final ctx = PlotRenderContext(
        ResolvedConfig(
          viewport: ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
        ),
        const PanZoom(),
        const Size(400, 300),
      );
      final series = FunctionSeries(expression: 'sin(T*x)');

      CurveSampling.sampleFunction(
        ctx,
        series,
        sampler.parser,
        const PlotParameters({'T': 0}),
        holder: sampler.cacheHolder,
      );
      CurveSampling.sampleFunction(
        ctx,
        series,
        sampler.parser,
        const PlotParameters({'T': 1}),
        holder: sampler.cacheHolder,
      );

      expect(sampler.cacheHolder.functionCache, hasLength(2));
    });

    test('SyncExpressionSampler owns a per-instance cache holder', () {
      final sampler = SyncExpressionSampler();
      expect(sampler.cacheHolder, isA<CurveCacheHolder>());
    });

    test('findNearest handles invalid points in binary search correctly', () {
      final config = ResolvedConfig(
        viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
      );
      const viewport = PanZoom();
      const size = Size(400.0, 300.0);
      final ctx = PlotRenderContext(config, viewport, size);

      final points = <SampledPoint>[];
      for (int i = 0; i < 20; i++) {
        final mathX = -10.0 + (i / 19.0) * 20.0;
        final valid = i < 8 || i > 12;
        points.add(
          SampledPoint(x: mathX, y: valid ? mathX : double.nan, valid: valid),
        );
      }
      final segmentStarts = [0, 13];
      final sampler = SampledCurve(points, segmentStarts);

      final cx = ctx.mapX(-5.0);
      final nearest = sampler.findNearest(
        Offset(cx, ctx.mapY(-5.0)),
        ctx,
        YAxisSide.left,
      );
      expect(nearest, isNotNull);
      expect(nearest!.x, closeTo(-5.0, 1.1));
    });
  });

  group('GridRenderer', () {
    test('cartesian minor grid stays phase-aligned while panned', () async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: 0.3,
          xMax: 2.3,
          yMin: -1,
          yMax: 1,
          lockAspectRatio: false,
        ),
        xAxis: const AxisStyle(step: 1),
        yAxis: const AxisStyle(step: 1),
        grid: const CartesianGrid(
          showMinor: true,
          minorSubdivisions: 5,
          color: Colors.transparent,
          minorColor: Colors.black,
          minorLineWidth: 1,
        ),
      );
      const size = Size(400, 300);
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
      GridRenderer.drawGrid(canvas, ctx);

      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);

      final byteData = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = byteData!.buffer.asUint8List();

      final minorCanvasX = ctx.mapX(1.2).round();
      final sampleY = (size.height / 2).round();
      final offset = (sampleY * size.width.toInt() + minorCanvasX) * 4;

      expect(bytes[offset], lessThan(250));
      expect(bytes[offset + 1], lessThan(250));
      expect(bytes[offset + 2], lessThan(250));
      expect(bytes[offset + 3], equals(255));
    });

    test(
      'polar radial line reaches visible area when origin is offscreen',
      () async {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: 10,
            xMax: 20,
            yMin: -5,
            yMax: 5,
            lockAspectRatio: false,
          ),
          grid: const PolarGrid(
            showMinor: false,
            color: Colors.black,
            lineWidth: 1,
            showRadiusLabels: false,
          ),
        );
        const size = Size(400, 300);
        final ctx = PlotRenderContext(config, const PanZoom(), size);

        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
        GridRenderer.drawGrid(canvas, ctx);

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
        final sampleX = (size.width / 2).round();
        final sampleY = (size.height / 2).round();
        final offset = (sampleY * size.width.toInt() + sampleX) * 4;

        expect(bytes[offset], lessThan(250));
        expect(bytes[offset + 1], lessThan(250));
        expect(bytes[offset + 2], lessThan(250));
        expect(bytes[offset + 3], equals(255));
      },
    );

    test(
      'polar grid draws radius labels for major concentric circles',
      () async {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: -5,
            xMax: 5,
            yMin: -5,
            yMax: 5,
            lockAspectRatio: true,
          ),
          grid: const PolarGrid(
            showMinor: false,
            color: Colors.transparent,
            showRadiusLabels: true,
          ),
        );
        const size = Size(400, 400);
        final ctx = PlotRenderContext(config, const PanZoom(), size);

        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
        GridRenderer.drawGrid(canvas, ctx);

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

        var nonWhiteCount = 0;
        for (var i = 0; i < bytes.length; i += 4) {
          if (bytes[i] < 250 || bytes[i + 1] < 250 || bytes[i + 2] < 250) {
            nonWhiteCount++;
          }
        }

        expect(nonWhiteCount, greaterThan(0));
      },
    );

    group('automatic pi spacing with AxisStyle(usePiLabels: true)', () {
      test('chooses pi-aligned xGridSpacing across zoom levels without explicit step', () {
        for (final span in <double>[
          math.pi * 0.5, // zoomed in -> pi/12 or pi/6
          math.pi * 2, // trig window -> pi/4 or pi/2
          math.pi * 4, // default 2*pi window -> pi/2 or pi
          math.pi * 20, // zoomed out -> multiples of pi
        ]) {
          final config = ResolvedConfig(
            viewport: ViewportSpec(
              xMin: -span / 2,
              xMax: span / 2,
              yMin: -2,
              yMax: 2,
              lockAspectRatio: false,
            ),
            xAxis: const AxisStyle(usePiLabels: true),
          );
          final ctx = PlotRenderContext(
            config,
            const PanZoom(),
            const Size(600, 400),
          );
          expect(
            PlotNumberFormatter.formatPi(ctx.xGridSpacing, ctx.xGridSpacing),
            isNotNull,
            reason: 'span=$span produced xGridSpacing=${ctx.xGridSpacing}',
          );
          expect(ctx.yGridSpacing, closeTo(1.0, 1e-9));
        }
      });

      test(
        'aspect-locked plot preserves pi X spacing alongside decimal Y spacing',
        () {
          final config = ResolvedConfig(
            viewport: ViewportSpec(
              xMin: -2 * math.pi,
              xMax: 2 * math.pi,
              yMin: -4,
              yMax: 4,
              lockAspectRatio: true,
            ),
            xAxis: const AxisStyle(usePiLabels: true),
          );
          final ctx = PlotRenderContext(
            config,
            const PanZoom(),
            const Size(600, 400),
          );
          expect(
            PlotNumberFormatter.formatPi(ctx.xGridSpacing, ctx.xGridSpacing),
            isNotNull,
          );
          expect(
            PlotNumberFormatter.formatPi(ctx.yGridSpacing, ctx.yGridSpacing),
            isNull,
          );
        },
      );

      test('explicit AxisStyle.step overrides automatic pi spacing and ultra-zoom falls back cleanly', () {
        final explicitCfg = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
          ),
          xAxis: AxisStyle(usePiLabels: true, step: math.pi / 3),
        );
        final explicitCtx = PlotRenderContext(
          explicitCfg,
          const PanZoom(),
          const Size(600, 400),
        );
        expect(explicitCtx.xGridSpacing, closeTo(math.pi / 3, 1e-12));

        final zoomedInCfg = ResolvedConfig(
          viewport: const ViewportSpec(
            xMin: -1e-4,
            xMax: 1e-4,
            yMin: -1e-4,
            yMax: 1e-4,
          ),
          xAxis: const AxisStyle(usePiLabels: true),
        );
        final zoomedInCtx = PlotRenderContext(
          zoomedInCfg,
          const PanZoom(),
          const Size(600, 400),
        );
        expect(zoomedInCtx.xGridSpacing, greaterThan(0));
        expect(zoomedInCtx.xGridSpacing, lessThan(1e-3));
      });
    });
  });
}
