import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

/// Every parameter-driven animation scenario the package can produce,
/// benchmarked as a real per-frame replot.
///
/// This is the companion to `animation_many_series_benchmark_test.dart` (the
/// single heaviest scene) and `frame_time_benchmark_test.dart` (micro-kernels).
/// It covers:
///
///  * each expression-driven series family on its own (compiled bulk lanes,
///    scalar/predicate lane, scalar point lane),
///  * geometry / transform-only animation,
///  * `SeriesTraceAnimation`'s per-frame `tMax` rewrite,
///  * the mixed multi-family scenes and the viewport/auto-fit sweeps from
///    `example/lib/pages/animation_stress_page.dart`,
///  * the 24-curve many-series stress scene.
///
/// Timings are `debugPrint`ed and never asserted against a wall clock — the
/// test VM is a JIT debug build, so absolute numbers are inflated relative to
/// a release device. The assertions pin correctness so no benchmark can pass
/// while silently sampling nothing. `doc/animation.md` records
/// the measured budget and how to interpret it.
void main() {
  const size = ui.Size(640, 480);
  // A 60 Hz frame is 16.67 ms. Every scenario, including the 24-curve
  // stress scene, is now budgeted at 60 FPS in a debug JIT build.
  const k60FpsMs = 1000 / 60;
  final config = ResolvedConfig(theme: PlotTheme.light());

  Future<void> bench(
    String name,
    List<PlotSeries> Function(int frame) makeSeries, {
    required Map<String, double> Function(int frame) parameters,
    required int expectedSeries,
    PanZoom Function(int frame)? viewport,
    ResolvedConfig Function(int frame)? configFor,
    PlotSamplingPhase phase = PlotSamplingPhase.interactive,
    bool expectCurvePoints = false,
    double budgetMs = k60FpsMs,
    int warmup = 4,
    int framesPerBatch = 8,
    int batches = 5,
  }) async {
    final sampler = SyncExpressionSampler(parser: MathParser());

    Future<PlotFrame> frameAt(int frame) => sampler.sample(
      PlotSampleRequest(
        spec: PlotSpec(series: makeSeries(frame)),
        config: configFor?.call(frame) ?? config,
        panZoom: viewport?.call(frame) ?? const PanZoom(),
        size: size,
        revision: frame,
        parameters: PlotParameters(parameters(frame)),
        phase: phase,
      ),
    );

    for (var i = 0; i < warmup; i++) {
      await frameAt(i);
    }

    final batchMeans = <double>[];
    PlotFrame? last;
    for (var batch = 0; batch < batches; batch++) {
      final sw = Stopwatch()..start();
      for (var i = 1; i <= framesPerBatch; i++) {
        last = await frameAt(batch * framesPerBatch + i + warmup);
      }
      sw.stop();
      batchMeans.add(sw.elapsedMilliseconds / framesPerBatch);
    }
    batchMeans.sort();
    final perFrame = batchMeans[batchMeans.length ~/ 2];

    if (expectCurvePoints) {
      final points = last!.series
          .whereType<SampledCurveSeries>()
          .expand((s) => s.curve.points)
          .where((p) => p.valid);
      expect(
        points,
        isNotEmpty,
        reason: '$name produced no valid curve points',
      );
    }
    expect(last!.series, hasLength(expectedSeries));

    // Timings are reported, never asserted: a shared CI runner can inflate
    // JIT wall-clock numbers well past the frame budget without any code
    // regression. tool/verify_goal.dart checks the reported budget with a
    // load tolerance; correctness assertions above keep the workload honest.
    debugPrint(
      'BENCH ANIM $name: ${perFrame.toStringAsFixed(2)} ms/frame '
      '(${(1000 / perFrame).toStringAsFixed(0)} FPS, debug JIT; '
      'budget ${budgetMs.toStringAsFixed(2)} ms)',
    );
  }

  Map<String, double> morph(int frame) => {
    'phase': 0.1 * frame,
    'spin': 0.17 * frame,
    'a': 1.5 + 0.2 * math.sin(0.07 * frame),
    'b': 0.6 + 0.1 * math.cos(0.05 * frame),
  };

  group('single-series animation', () {
    test('BENCH ANIM single function morph', () async {
      final series = [
        FunctionSeries(expression: 'sin(a*x + phase) + 0.2*cos(b*x)'),
      ];
      await bench(
        'single function (10 curves)',
        (_) => series,
        parameters: morph,
        expectedSeries: 1,
        expectCurvePoints: true,
      );
    });

    test('BENCH ANIM single parametric morph', () async {
      final series = [
        ParametricSeries(
          xExpression: 'r*cos(3*t + phase)',
          yExpression: 'r*sin(4*t - spin)',
          tMin: '0',
          tMax: '4 * pi',
        ),
      ];
      await bench(
        'single parametric 4pi',
        (_) => series,
        parameters: (f) => {...morph(f), 'r': 1.0},
        expectedSeries: 1,
        expectCurvePoints: true,
      );
    });

    test('BENCH ANIM single polar morph', () async {
      final series = [
        PolarSeries(
          rExpression: '0.6 + 0.35*cos(11*theta + phase)',
          thetaMax: '6 * pi',
        ),
      ];
      await bench(
        'single polar 6pi',
        (_) => series,
        parameters: morph,
        expectedSeries: 1,
        expectCurvePoints: true,
      );
    });

    test('BENCH ANIM single implicit morph', () async {
      final series = [ImplicitSeries(expression: '(x-a)^2 + (y-b)^2 - 1')];
      await bench(
        'single implicit',
        (_) => series,
        parameters: morph,
        expectedSeries: 1,
      );
    });

    test('BENCH ANIM single contour morph', () async {
      final series = [ContourSeries(expression: 'sin(a*x)*cos(y) + 0.2*phase')];
      await bench(
        'single contour',
        (_) => series,
        parameters: morph,
        expectedSeries: 1,
      );
    });

    test('BENCH ANIM single vector field morph', () async {
      final series = [
        VectorFieldSeries(dxExpression: '-y + a', dyExpression: 'x + phase'),
      ];
      await bench(
        'single vector field',
        (_) => series,
        parameters: morph,
        expectedSeries: 1,
      );
    });

    test('BENCH ANIM single slope field morph', () async {
      final series = [SlopeFieldSeries(expression: 'x - y + phase')];
      await bench(
        'single slope field',
        (_) => series,
        parameters: morph,
        expectedSeries: 1,
      );
    });

    test('BENCH ANIM single heatmap morph', () async {
      final series = [HeatmapSeries(expression: 'sin(a*x)*cos(y + phase)')];
      await bench(
        'single heatmap',
        (_) => series,
        parameters: morph,
        expectedSeries: 1,
      );
    });

    test('BENCH ANIM single region-between morph', () async {
      final series = [
        RegionBetweenSeries(
          upperExpression: 'sin(x + phase)',
          lowerExpression: '0.3*x',
          xMin: '-4',
          xMax: '4',
        ),
      ];
      await bench(
        'single region between',
        (_) => series,
        parameters: morph,
        expectedSeries: 1,
      );
    });

    test('BENCH ANIM single predicate curve (scalar lane)', () async {
      final series = [
        ParametricSeries(
          xExpression: 'cos(t) + 0.3*cos(9*t + phase)',
          yExpression: 'sin(t) + 0.3*sin(9*t + spin)',
          tMin: '0',
          tMax: '2 * pi',
          domainPredicate: 'cos(t) > 0',
        ),
      ];
      await bench(
        'single predicate parametric',
        (_) => series,
        parameters: morph,
        expectedSeries: 1,
        expectCurvePoints: true,
      );
    });

    test('BENCH ANIM single geometry transform', () async {
      // Rebuild polygon vertices each frame: the analytic geometry path has
      // no parser work, so this measures the pass-through sampling floor.
      await bench(
        'single polygon transform',
        (frame) {
          final a = 0.1 * frame;
          return [
            PolygonSeries(
              vertices: [
                for (var i = 0; i < 8; i++)
                  PlotPoint.at(
                    math.cos(2 * math.pi * i / 8 + a),
                    math.sin(2 * math.pi * i / 8 + a),
                  ),
              ],
              filled: true,
            ),
          ];
        },
        parameters: (_) => const {},
        expectedSeries: 1,
      );
    });

    test('BENCH ANIM single trace tMax rewrite', () async {
      // Mirrors SeriesTraceAnimation: the tMax string changes every tick,
      // so both the parse cache and the curve cache miss each frame.
      await bench(
        'single trace tMax rewrite',
        (frame) => [
          ParametricSeries(
            xExpression: 'cos(3*t)',
            yExpression: 'sin(2*t)',
            tMin: '0',
            tMax: (0.5 + 5.5 * ((frame % 60) / 60)).toString(),
          ),
        ],
        parameters: (_) => const {},
        expectedSeries: 1,
        expectCurvePoints: true,
      );
    });
  });

  group('multi-series animation', () {
    List<PlotSeries> mixed() => [
      FunctionSeries(expression: 'sin(a*x + phase)'),
      ParametricSeries(
        xExpression: 'cos(3*t + phase)',
        yExpression: 'sin(4*t + spin)',
        tMax: '4 * pi',
      ),
      PolarSeries(
        rExpression: '0.6 + 0.35*cos(11*theta + phase)',
        thetaMax: '6 * pi',
      ),
      ImplicitSeries(expression: 'x^2 + y^2 - (1 + 0.1*phase)'),
      VectorFieldSeries(dxExpression: '-y', dyExpression: 'x + phase'),
      SlopeFieldSeries(expression: 'x - y + phase'),
      HeatmapSeries(expression: 'sin(a*x)*cos(y + phase)'),
      RegionBetweenSeries(
        upperExpression: 'cos(x + phase)',
        lowerExpression: '0.2*x',
        xMin: '-4',
        xMax: '4',
      ),
    ];

    test('BENCH ANIM mixed 8 families', () async {
      final series = mixed();
      await bench(
        'mixed 8 families',
        (_) => series,
        parameters: morph,
        expectedSeries: 8,
        expectCurvePoints: true,
      );
    });

    test('BENCH ANIM mixed 8 families paint', () async {
      // End-to-end frame: one sample plus one paint into an offscreen picture.
      final sampler = SyncExpressionSampler(parser: MathParser());
      final series = mixed();
      late PlotFrame frame;
      for (var i = 0; i < 4; i++) {
        frame = await sampler.sample(
          PlotSampleRequest(
            spec: PlotSpec(series: series),
            config: config,
            panZoom: const PanZoom(),
            size: size,
            revision: i,
            parameters: PlotParameters(morph(i)),
            phase: PlotSamplingPhase.interactive,
          ),
        );
      }
      const viewport = PanZoom();
      final ctx = PlotRenderContext(config, viewport, size);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      addTearDown(() => recorder.endRecording().dispose());
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        StaticPlotPainter(
          frame: frame,
          config: config,
          panZoom: viewport,
          ctx: ctx,
        ).paint(canvas, size);
      }
      sw.stop();
      debugPrint(
        'BENCH ANIM mixed 8 families paint: '
        '${(sw.elapsedMilliseconds / 20).toStringAsFixed(2)} ms/frame '
        '(${(20000 / sw.elapsedMilliseconds).toStringAsFixed(0)} FPS, debug JIT)',
      );
      expect(frame.series, hasLength(8));
    });

    test('BENCH ANIM full stress 5 (tab 0)', () async {
      final series = [
        for (var i = 0; i < 3; i++)
          ParametricSeries(
            xExpression: 'cos(${(i + 3)}*t + phase)',
            yExpression: 'sin(${(i + 2)}*t + spin)',
            tMin: '0',
            tMax: '20 * pi',
          ),
        PolygonSeries.regular(center: PlotPoint.zero, sides: 6, radius: '1.12'),
        PointSeries(position: PlotPoint('1.12*cos(phase)', '1.12*sin(phase)')),
      ];
      await bench(
        'full stress 5 (20pi sweeps)',
        (_) => series,
        parameters: morph,
        expectedSeries: 5,
        expectCurvePoints: true,
      );
    });

    test('BENCH ANIM viewport sweep (tab 3)', () async {
      final series = [
        ParametricSeries(
          xExpression: '(0.8 + 0.2*cos(7*t + phase))*cos(t)',
          yExpression: '(0.8 + 0.2*cos(7*t + phase))*sin(t)',
          tMin: '0',
          tMax: '12 * pi',
        ),
        PolarSeries(
          rExpression: '0.6 + 0.35*cos(11*theta + phase)',
          thetaMax: '6 * pi',
        ),
      ];
      await bench(
        'viewport zoom sweep 1x-20x',
        (_) => series,
        parameters: morph,
        expectedSeries: 2,
        expectCurvePoints: true,
        configFor: (frame) {
          final zoom = 1.0 + 19.0 * ((math.sin(0.05 * frame) + 1) / 2);
          final half = 1.2 / zoom;
          return ResolvedConfig(
            theme: PlotTheme.light(),
            viewport: ViewportSpec.square(half),
          );
        },
      );
    });

    test('BENCH ANIM rapid scrub (tab 8)', () async {
      final series = [
        ParametricSeries(
          xExpression: 'cos(5*t + phase)*cos(t)',
          yExpression: 'cos(5*t + spin)*sin(t)',
          tMin: '0',
          tMax: '10 * pi',
        ),
        PolarSeries(
          rExpression: '0.7 + 0.25*cos(7*theta + phase)',
          thetaMax: '4 * pi',
        ),
      ];
      await bench(
        'rapid scrub 10pi',
        (_) => series,
        parameters: (f) => {'phase': 0.9 * f, 'spin': 1.3 * f},
        expectedSeries: 2,
        expectCurvePoints: true,
      );
    });

    test('BENCH ANIM many series 24 (tab 6)', () async {
      final series = [
        for (var i = 0; i < 24; i++)
          ParametricSeries(
            xExpression:
                '${(0.35 + i * 0.026).toStringAsFixed(3)}*cos(${(i + 1)}*t + phase)',
            yExpression:
                '${(0.35 + i * 0.026).toStringAsFixed(3)}*sin(${(i + 1)}*t + spin)',
            tMin: '0',
            tMax: '4 * pi',
          ),
      ];
      await bench(
        'many series 24 (4pi)',
        (_) => series,
        parameters: (f) => {'phase': 0.3 * f, 'spin': 0.5 * f},
        expectedSeries: 24,
        expectCurvePoints: true,
      );
    });
  });
}
