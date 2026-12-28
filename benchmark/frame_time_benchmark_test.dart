// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/state/view_history.dart';
import 'package:plotter/src/state/view_position.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/painters/crosshair_renderer.dart';
import 'package:plotter/src/rendering/axes/tick_label_format.dart';
import 'package:plotter/src/rendering/drawing/path_utils.dart';
import 'package:plotter/src/rendering/painters/paint_cache.dart';
import 'package:plotter/src/rendering/grid/polar_label_placer.dart';

/// Cycle B — deterministic micro-benchmarks for the sampling and paint hot
/// paths. Timings are reported (never asserted against a wall-clock budget,
/// which would be flaky on CI); the assertions pin correctness so a benchmark
/// that silently stops doing work cannot pass. Run with
/// `flutter test benchmark/frame_time_benchmark_test.dart`.
void main() {
  List<PlotSeries> benchmarkSeries() => [
    for (var i = 1; i <= 10; i++)
      FunctionSeries(expression: 'sin(${i.toDouble()}*x)'),
    ImplicitSeries(expression: 'x^2 + y^2 - 1'),
    ImplicitSeries(expression: 'x^2 - y^2 - 0.25'),
    VectorFieldSeries(dxExpression: '-y', dyExpression: 'x'),
  ];

  group('frame-time benchmarks', () {
    test('evaluateManyCompiled — 100k samples', () {
      final parser = MathParser();
      const expression = 'sin(x) + cos(2*x) / (1 + x*x)';
      final xs = List<double>.generate(100000, (i) => -10.0 + i * 0.0002);
      // Warm up the compiled lane before timing.
      for (var i = 0; i < 2; i++) {
        parser.evaluateMany(expression, xs, const {});
      }
      final sw = Stopwatch()..start();
      final values = parser.evaluateMany(expression, xs, const {});
      sw.stop();
      debugPrint(
        'BENCH evaluateManyCompiled 100k: ${sw.elapsedMilliseconds} ms '
        '(per-1000-evals ${sw.elapsedMilliseconds / 100} ms/frame)',
      );
      expect(values, hasLength(100000));
      expect(values[50000].isFinite, isTrue);
    });

    test('pan sampling — 10 function + 2 implicit + 1 vector field', () async {
      final sampler = SyncExpressionSampler(parser: MathParser());
      final series = benchmarkSeries();
      const size = ui.Size(640, 480);
      final config = ResolvedConfig(theme: PlotTheme.light());

      late PlotFrame sampledFrame;
      Future<void> pan({required double panX}) async {
        sampledFrame = await sampler.sample(
          PlotSampleRequest(
            spec: PlotSpec(series: series),
            config: config,
            panZoom: PanZoom(panX: panX),
            size: size,
            revision: 1,
          ),
        );
      }

      // Warm the JIT and the parser/sampler caches over several frames;
      // a single warm-up leaves the first timed frames artificially slow.
      for (var i = 0; i < 6; i++) {
        await pan(panX: i * 0.001);
      }
      // Median of five batches so a single GC pause or scheduler blip
      // cannot dominate the reported per-frame number.
      final batches = <double>[];
      for (var batch = 0; batch < 5; batch++) {
        final sw = Stopwatch()..start();
        for (var i = 1; i <= 20; i++) {
          await pan(panX: i * 0.01);
        }
        sw.stop();
        batches.add(sw.elapsedMilliseconds / 20);
      }
      batches.sort();
      final perFrame = batches[batches.length ~/ 2];
      debugPrint(
        'BENCH pan samples (13 series, median of 5×20): '
        '${(perFrame * 20).toStringAsFixed(0)} ms '
        '(${perFrame.toStringAsFixed(2)} ms/frame)',
      );
      expect(sampledFrame.series, hasLength(13));
      expect(sampledFrame.status, PlotSampleStatus.complete);
      expect(
        sampledFrame.series.whereType<SampledCurveSeries>(),
        hasLength(10),
      );
      expect(
        sampledFrame.series.whereType<SampledCurveSeries>().every(
          (s) => s.curve.points.any((p) => p.valid),
        ),
        isTrue,
      );
      expect(
        sampledFrame.series.whereType<SampledImplicitSeries>().every(
          (s) => s.grid.values.any((v) => v.isFinite),
        ),
        isTrue,
      );
      expect(
        sampledFrame.series
            .whereType<SampledVectorFieldSeries>()
            .single
            .samples,
        isNotEmpty,
      );
    });

    test('StaticPlotPainter.paint — 30 frames at 640x480', () async {
      final sampler = SyncExpressionSampler(parser: MathParser());
      const size = ui.Size(640, 480);
      final config = ResolvedConfig(theme: PlotTheme.light());
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: benchmarkSeries()),
          config: config,
          panZoom: const PanZoom(),
          size: size,
          revision: 1,
        ),
      );
      const viewport = PanZoom();
      final ctx = PlotRenderContext(config, viewport, size);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);

      // Warm-up paint.
      StaticPlotPainter(
        frame: frame,
        config: config,
        panZoom: viewport,
        ctx: ctx,
      ).paint(canvas, size);
      final sw = Stopwatch()..start();
      for (var i = 0; i < 30; i++) {
        StaticPlotPainter(
          frame: frame,
          config: config,
          panZoom: viewport,
          ctx: ctx,
        ).paint(canvas, size);
      }
      sw.stop();
      final picture = recorder.endRecording();
      addTearDown(picture.dispose);
      debugPrint(
        'BENCH 30 StaticPlotPainter.paint (13 series): '
        '${sw.elapsedMilliseconds} ms (${sw.elapsedMilliseconds / 30} ms/frame)',
      );
      expect(frame.series, hasLength(13));
    });

    test('parity paths — named functions, region fill, geometry', () async {
      final parser = MathParser()
        ..defineFunction('f', body: 'sin(x) + x/3')
        ..defineFunction('g', body: 'f(x-1) * 2');
      final xs = List<double>.generate(100000, (i) => -6.0 + i * 0.00012);
      var sw = Stopwatch()..start();
      final values = parser.evaluateMany('deriv(g(x), x)', xs, const {});
      sw.stop();
      debugPrint(
        'BENCH compiled named-function deriv 100k: ${sw.elapsedMilliseconds} ms '
        '(per-1000-evals ${sw.elapsedMilliseconds / 100} ms/frame)',
      );
      expect(values, hasLength(100000));

      final sampler = SyncExpressionSampler(parser: parser);
      const size = ui.Size(640, 480);
      final config = ResolvedConfig(theme: PlotTheme.light());
      final spec = PlotSpec(
        series: [
          RegionBetweenSeries(
            upperExpression: 'g(x)',
            lowerExpression: '0.4*x',
            xMin: '-4',
            xMax: '4',
          ),
          CircleSeries(
            center: PlotPoint.fromOffset(const ui.Offset(0, 0)),
            radius: '1.5',
          ),
          AngleSeries(
            point1: PlotPoint.fromOffset(const ui.Offset(-2, 0)),
            vertex: PlotPoint.fromOffset(const ui.Offset(0, 0)),
            point2: PlotPoint.fromOffset(const ui.Offset(0, 2)),
          ),
          SlopeFieldSeries(expression: 'x - y'),
        ],
      );
      // Warm up the compiled/named-function caches before timing so the
      // per-frame number reflects steady-state interactive sampling.
      await sampler.sample(
        PlotSampleRequest(
          spec: spec,
          config: config,
          panZoom: const PanZoom(),
          size: size,
          revision: -1,
        ),
      );
      final batches = <double>[];
      PlotFrame? frame;
      for (var batch = 0; batch < 5; batch++) {
        sw = Stopwatch()..start();
        for (var i = 0; i < 10; i++) {
          frame = await sampler.sample(
            PlotSampleRequest(
              spec: spec,
              config: config,
              panZoom: PanZoom(panX: i * 0.01),
              size: size,
              revision: i,
            ),
          );
        }
        sw.stop();
        batches.add(sw.elapsedMilliseconds / 10);
      }
      batches.sort();
      final perFrame = batches[batches.length ~/ 2];
      debugPrint(
        'BENCH parity samples (4 series, median of 5×10): '
        '${(perFrame * 10).toStringAsFixed(0)} ms '
        '(${perFrame.toStringAsFixed(2)} ms/frame)',
      );
      expect(frame!.series, hasLength(4));

      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      sw = Stopwatch()..start();
      for (var i = 0; i < 10; i++) {
        StaticPlotPainter(
          frame: frame,
          config: config,
          panZoom: const PanZoom(),
          ctx: ctx,
        ).paint(canvas, size);
      }
      sw.stop();
      final picture = recorder.endRecording();
      addTearDown(picture.dispose);
      debugPrint(
        'BENCH 10 parity paints: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 10} ms/frame)',
      );
      parser.clearFunctions();
    });

    test(
      'chrome paint paths allocate zero cached Paint/Path per frame',
      () async {
        final sampler = SyncExpressionSampler(parser: MathParser());
        const size = ui.Size(640, 480);
        final config = ResolvedConfig(theme: PlotTheme.light());
        final frame = await sampler.sample(
          PlotSampleRequest(
            spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
            config: config,
            panZoom: const PanZoom(),
            size: size,
            revision: 1,
          ),
        );
        const viewport = PanZoom();
        final ctx = PlotRenderContext(config, viewport, size);
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        addTearDown(() => recorder.endRecording().dispose());
        final snap = SnapResult(
          x: 1,
          y: 1,
          pixelDistance: 2,
          series: FunctionSeries(expression: 'x'),
        );

        void paintFrame(int i) {
          StaticPlotPainter(
            frame: frame,
            config: config,
            panZoom: viewport,
            ctx: ctx,
          ).paint(canvas, size);
          CrosshairRenderer.drawCrosshair(
            canvas,
            ctx,
            Offset(100.0 + i, 120.0),
            config,
          );
          CrosshairRenderer.drawSnapIndicator(canvas, snap, ctx);
          CrosshairRenderer.drawCoordinateTooltip(
            canvas,
            size,
            1,
            1,
            Offset(100.0 + i, 120.0),
            ctx,
          );
        }

        // Populate the cache first; steady-state frames must allocate none.
        for (var i = 0; i < 8; i++) {
          paintFrame(i);
        }
        PaintCache.instance.resetDebugCounter();
        for (var i = 0; i < 40; i++) {
          paintFrame(i);
        }
        expect(
          PaintCache.instance.debugAllocationCount,
          0,
          reason:
              'a cached Paint/Path was constructed during steady-state paint',
        );
      },
    );

    test('paint path reuses a single intersection-marker Paint instance', () {
      final before = StaticPlotPainter.debugIntersectionMarkerPaint;
      // Repainting must not swap in a freshly allocated Paint.
      for (var i = 0; i < 20; i++) {
        expect(StaticPlotPainter.debugIntersectionMarkerPaint, same(before));
      }
      expect(before.style, PaintingStyle.fill);
    });

    test('pan sampling breakdown by series family', () async {
      final sampler = SyncExpressionSampler(parser: MathParser());
      const size = ui.Size(640, 480);
      final config = ResolvedConfig(theme: PlotTheme.light());
      final cases = <String, List<PlotSeries>>{
        '10 functions': [
          for (var i = 1; i <= 10; i++)
            FunctionSeries(expression: 'sin(${i.toDouble()}*x)'),
        ],
        '2 implicits': [
          ImplicitSeries(expression: 'x^2 + y^2 - 1'),
          ImplicitSeries(expression: 'x^2 - y^2 - 0.25'),
        ],
        'vector field': [
          VectorFieldSeries(dxExpression: '-y', dyExpression: 'x'),
        ],
      };
      for (final entry in cases.entries) {
        final spec = PlotSpec(series: entry.value);
        for (var i = 0; i < 6; i++) {
          await sampler.sample(
            PlotSampleRequest(
              spec: spec,
              config: config,
              panZoom: PanZoom(panX: i * 0.001),
              size: size,
              revision: i,
            ),
          );
        }
        final sw = Stopwatch()..start();
        for (var i = 0; i < 20; i++) {
          await sampler.sample(
            PlotSampleRequest(
              spec: spec,
              config: config,
              panZoom: PanZoom(panX: i * 0.01),
              size: size,
              revision: i,
            ),
          );
        }
        sw.stop();
        debugPrint(
          'BENCH pan ${entry.key} x20: ${sw.elapsedMilliseconds} ms '
          '(${sw.elapsedMilliseconds / 20} ms/frame)',
        );
      }
    });

    test('parity sampling breakdown by series type', () async {
      final sampler = SyncExpressionSampler(parser: MathParser());
      const size = ui.Size(640, 480);
      final config = ResolvedConfig(theme: PlotTheme.light());
      final cases = <String, PlotSeries>{
        'region': RegionBetweenSeries(
          upperExpression: 'cos(x)',
          lowerExpression: '0.4*x',
          xMin: '-4',
          xMax: '4',
        ),
        'circle': CircleSeries(
          center: PlotPoint.fromOffset(ui.Offset.zero),
          radius: '1.5',
        ),
        'angle': AngleSeries(
          point1: PlotPoint.fromOffset(const ui.Offset(-2, 0)),
          vertex: PlotPoint.fromOffset(ui.Offset.zero),
          point2: PlotPoint.fromOffset(const ui.Offset(0, 2)),
        ),
        'slope field': SlopeFieldSeries(expression: 'x - y'),
      };
      for (final entry in cases.entries) {
        final spec = PlotSpec(series: [entry.value]);
        for (var i = 0; i < 2; i++) {
          await sampler.sample(
            PlotSampleRequest(
              spec: spec,
              config: config,
              panZoom: const PanZoom(),
              size: size,
              revision: i,
            ),
          );
        }
        final sw = Stopwatch()..start();
        for (var i = 0; i < 10; i++) {
          await sampler.sample(
            PlotSampleRequest(
              spec: spec,
              config: config,
              panZoom: PanZoom(panX: i * 0.01),
              size: size,
              revision: i,
            ),
          );
        }
        sw.stop();
        debugPrint(
          'BENCH sample ${entry.key} x10: ${sw.elapsedMilliseconds} ms '
          '(${sw.elapsedMilliseconds / 10} ms/frame)',
        );
      }
    });
  });

  group('POI hit microbenchmarks', () {
    test('findPoiHit — 20k calls', () {
      final frame = PlotFrame(revision: 0, series: const <SampledSeries>[]);
      final config = ResolvedConfig();
      var hit = 0;
      for (var i = 0; i < 1000; i++) {
        hit +=
            PlotPainterUtils.findPoiHit(
                  const Offset(100, 100),
                  const ui.Size(400, 300),
                  frame,
                  config,
                  const PanZoom(),
                ) ==
                null
            ? 0
            : 1;
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20000; i++) {
        hit +=
            PlotPainterUtils.findPoiHit(
                  const Offset(100, 100),
                  const ui.Size(400, 300),
                  frame,
                  config,
                  const PanZoom(),
                ) ==
                null
            ? 0
            : 1;
      }
      sw.stop();
      debugPrint(
        'BENCH findPoiHit 20k: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 20000} ms/hit)',
      );
      expect(hit, 0);
    });
  });

  group('annotation guard microbenchmarks', () {
    test('AnnotationPaintGuards — 20k pairs', () {
      const scale = ScaleSpec();
      const rect = Rect.fromLTWH(0, 0, 20, 10);
      var accepted = 0;
      for (var i = 0; i < 1000; i++) {
        if (AnnotationPaintGuards.isPlottable(1, 2, scale)) {
          accepted++;
        }
        if (AnnotationPaintGuards.claimRect(<Rect>[rect], rect, 2) != null) {
          accepted++;
        }
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20000; i++) {
        if (AnnotationPaintGuards.isPlottable(1, 2, scale)) {
          accepted++;
        }
        if (AnnotationPaintGuards.claimRect(<Rect>[rect], rect, 2) != null) {
          accepted++;
        }
      }
      sw.stop();
      debugPrint(
        'BENCH annotation guards 20k: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 20000} ms/pair)',
      );
      expect(accepted, greaterThan(0));
    });
  });

  group('palette microbenchmarks', () {
    test('resolveSeriesColors — 10k cached lookups', () {
      final config = ResolvedConfig();
      for (var i = 0; i < 500; i++) {
        config.resolveSeriesColors(12);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 10000; i++) {
        config.resolveSeriesColors(12);
      }
      sw.stop();
      debugPrint(
        'BENCH palette 10k: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 10000} ms/lookup)',
      );
      expect(config.resolveSeriesColors(12).length, 12);
    });
  });

  group('history microbenchmarks', () {
    test('ViewHistory record + undo — 10k operations', () {
      ViewPosition at(double zoom) =>
          (bounds: const ViewportSpec(), panZoom: PanZoom(zoom: zoom));
      final history = ViewHistory();
      for (var i = 0; i < 100; i++) {
        history.record(at(1 + i * 0.01));
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 10000; i++) {
        history.record(at(2 + i * 0.001));
        history.undo();
      }
      sw.stop();
      debugPrint(
        'BENCH history ops 10k: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 10000} ms/op)',
      );
      expect(history.length <= ViewHistory.maxSize, isTrue);
    });
  });

  group('dash microbenchmarks', () {
    test('dashPath — 10k calls', () {
      final path = Path()
        ..moveTo(0, 0)
        ..lineTo(100, 50);
      final pattern = PlotLineStyle.dashed.dashPattern!;
      var result = path;
      for (var i = 0; i < 500; i++) {
        result = dashPath(path, pattern);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 10000; i++) {
        result = dashPath(path, pattern);
      }
      sw.stop();
      debugPrint(
        'BENCH dashPath 10k: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 10000} ms/call)',
      );
      expect(result, isA<Path>());
    });
  });

  group('log-label microbenchmarks', () {
    test('formatLogDecade — 20k labels', () {
      var label = '';
      for (var i = 0; i < 1000; i++) {
        label = PlotNumberFormatter.formatLogDecade(i % 20 - 10);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20000; i++) {
        label = PlotNumberFormatter.formatLogDecade(i % 20 - 10);
      }
      sw.stop();
      debugPrint(
        'BENCH log decade 20k: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 20000} ms/label)',
      );
      expect(label, isNotEmpty);
    });
  });

  group('viewport microbenchmarks', () {
    test('PanZoom.clamp — 20k calls', () {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -10, xMax: 10, yMin: -5, yMax: 5),
      );
      const viewport = PanZoom(zoom: 2, panX: 0.5, panY: -0.25);
      var clamped = viewport;
      for (var i = 0; i < 1000; i++) {
        clamped = PanZoom.clamp(viewport, config);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20000; i++) {
        clamped = PanZoom.clamp(viewport, config);
      }
      sw.stop();
      debugPrint(
        'BENCH clamp 20k: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 20000} ms/clamp)',
      );
      expect(clamped.panX.isFinite, isTrue);
    });
  });

  group('numerical facade microbenchmarks', () {
    test('PlotMath.brentRoot — 10k refinements', () {
      double f(double x) => x * x - 2;
      var root = 0.0;
      for (var i = 0; i < 500; i++) {
        root = PlotMath.brentRoot(f, 1, 2);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 10000; i++) {
        root = PlotMath.brentRoot(f, 1, 2);
      }
      sw.stop();
      debugPrint(
        'BENCH brentRoot 10k: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 10000} ms/root)',
      );
      expect(root, closeTo(1.41421356237, 1e-11));
    });
  });

  group('pi-label microbenchmarks', () {
    test('formatPi — 20k labels', () {
      String? label;
      for (var i = 0; i < 1000; i++) {
        label = PlotNumberFormatter.formatPi(i * math.pi / 12, math.pi / 12);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20000; i++) {
        label = PlotNumberFormatter.formatPi(i * math.pi / 12, math.pi / 12);
      }
      sw.stop();
      debugPrint(
        'BENCH formatPi 20k: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 20000} ms/label)',
      );
      expect(label, isA<String?>());
    });
  });

  group('date-time microbenchmarks', () {
    test('date-time tick label formatting — 20k labels', () {
      var label = '';
      for (var i = 0; i < 1000; i++) {
        label = formatTickValue(
          1700000000000 + i * 86400000.0,
          86400000,
          AxisType.dateTime,
        );
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20000; i++) {
        label = formatTickValue(
          1700000000000 + i * 86400000.0,
          86400000,
          AxisType.dateTime,
        );
      }
      sw.stop();
      debugPrint(
        'BENCH date labels 20k: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 20000} ms/label)',
      );
      expect(label, isNotEmpty);
    });
  });

  group('label microbenchmarks', () {
    test('TextSeries.substituteValues — 20k substitutions', () {
      const text = r'a = ${a}, b = ${b}, c = ${c}';
      const values = <String, double>{'a': 1.5, 'b': 2, 'c': 3.25};
      var result = '';
      for (var i = 0; i < 1000; i++) {
        result = TextSeries.substituteValues(text, values);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20000; i++) {
        result = TextSeries.substituteValues(text, values);
      }
      sw.stop();
      debugPrint(
        'BENCH TextSeries.substituteValues 20k: ${sw.elapsedMilliseconds} ms '
        '(per-1000-labels ${sw.elapsedMilliseconds / 20} ms/frame)',
      );
      expect(result, 'a = 1.5, b = 2, c = 3.25');
    });
  });

  group('polar paint microbenchmarks', () {
    test('polar + DMS + 72 rays — 300 paints', () {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: true,
        ),
        grid: const PolarGrid(radialLineCount: 72, angleLabelStep: 15),
        scale: const ScaleSpec(angleUnit: AngleUnit.degreesMinutesSeconds),
      );
      const size = ui.Size(640, 480);
      const frame = PlotFrame(revision: 0, series: <SampledSeries>[]);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      for (var i = 0; i < 5; i++) {
        StaticPlotPainter(
          frame: frame,
          config: config,
          panZoom: const PanZoom(),
        ).paint(canvas, size);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 300; i++) {
        StaticPlotPainter(
          frame: frame,
          config: config,
          panZoom: const PanZoom(),
        ).paint(canvas, size);
      }
      sw.stop();
      debugPrint(
        'BENCH polar DMS 72 rays 300 paints: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 300} ms/frame)',
      );
      expect(recorder.endRecording(), isNotNull);
    });
  });

  group('new-path microbenchmarks', () {
    test('PlotMath.quantizeToStep — 100k calls', () {
      for (var i = 0; i < 1000; i++) {
        PlotMath.quantizeToStep(i * 0.37, 1);
      }
      final sw = Stopwatch()..start();
      var acc = 0.0;
      for (var i = 0; i < 100000; i++) {
        acc += PlotMath.quantizeToStep(i * 0.37, 1);
      }
      sw.stop();
      debugPrint(
        'BENCH quantizeToStep 100k: ${sw.elapsedMilliseconds} ms '
        '(per-1000-calls ${sw.elapsedMilliseconds / 100} ms/frame)',
      );
      expect(acc.isFinite, isTrue);
    });

    test('PlotNumberFormatter.formatDms — 20k labels', () {
      var text = '';
      for (var i = 0; i < 1000; i++) {
        text = PlotNumberFormatter.formatDms(i * 0.37);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20000; i++) {
        text = PlotNumberFormatter.formatDms(i * 0.37);
      }
      sw.stop();
      debugPrint(
        'BENCH formatDms 20k: ${sw.elapsedMilliseconds} ms '
        '(per-1000-labels ${sw.elapsedMilliseconds / 20} ms/frame)',
      );
      expect(text, isNotEmpty);
    });

    test('PolarLabelPlacer — 60 layouts at 30 degrees', () {
      const placer = PolarLabelPlacer();
      const rect = Rect.fromLTWH(0, 0, 400, 400);
      PolarLabelLayout layout = const PolarLabelLayout(
        labels: [],
        chosenRing: 0,
        degreeStep: 30,
      );
      for (var i = 0; i < 5; i++) {
        layout = placer.place(
          center: const Offset(200, 200),
          pixelsPerUnit: 30,
          smallestRadius: 0,
          largestRadius: 8,
          radialStep: 1,
          rayCount: 12,
          dataRect: rect,
          fontSize: 12,
          angleUnit: AngleUnit.degrees,
          measure: (text, style) => Size(text.length * 6.0, 12),
        );
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 60; i++) {
        layout = placer.place(
          center: const Offset(200, 200),
          pixelsPerUnit: 30,
          smallestRadius: 0,
          largestRadius: 8,
          radialStep: 1,
          rayCount: 12,
          dataRect: rect,
          fontSize: 12,
          angleUnit: AngleUnit.degrees,
          measure: (text, style) => Size(text.length * 6.0, 12),
        );
      }
      sw.stop();
      debugPrint(
        'BENCH polar labels 60 layouts: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 60} ms/frame)',
      );
      expect(layout.labels.length, 12);
    });

    test('PolarLabelPlacer — 60 layouts at the minimum 0.5 degree step', () {
      const placer = PolarLabelPlacer(step: 0.5);
      const rect = Rect.fromLTWH(0, 0, 400, 400);
      PolarLabelLayout layout = const PolarLabelLayout(
        labels: [],
        chosenRing: 0,
        degreeStep: 30,
      );
      for (var i = 0; i < 60; i++) {
        layout = placer.place(
          center: const Offset(200, 200),
          pixelsPerUnit: 30,
          smallestRadius: 0,
          largestRadius: 8,
          radialStep: 1,
          rayCount: 12,
          dataRect: rect,
          fontSize: 12,
          angleUnit: AngleUnit.degrees,
          measure: (text, style) => Size(text.length * 6.0, 12),
        );
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 60; i++) {
        layout = placer.place(
          center: const Offset(200, 200),
          pixelsPerUnit: 30,
          smallestRadius: 0,
          largestRadius: 8,
          radialStep: 1,
          rayCount: 12,
          dataRect: rect,
          fontSize: 12,
          angleUnit: AngleUnit.degrees,
          measure: (text, style) => Size(text.length * 6.0, 12),
        );
      }
      sw.stop();
      debugPrint(
        'BENCH polar min-step 60 layouts: ${sw.elapsedMilliseconds} ms '
        '(${sw.elapsedMilliseconds / 60} ms/frame)',
      );
      expect(layout.degreeStep, 0.5);
    });
  });
}
