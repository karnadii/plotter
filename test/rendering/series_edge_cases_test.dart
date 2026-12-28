import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

/// Regression tests for a batch of series fixes: text rotation pivot,
/// slope DoS caps, vector validation, number-line/heatmap/vector-field
/// validation, contour banding, polar sampleCount floor and sampler arity
/// throws.
PlotRenderContext _ctx() {
  const viewport = vp.ViewportSpec(
    xMin: -5,
    xMax: 5,
    yMin: -5,
    yMax: 5,
    lockAspectRatio: false,
  );
  final config = ResolvedConfig().copyWith(viewport: viewport);
  return PlotRenderContext(config, const PanZoom(), const Size(400, 400));
}

void main() {
  group('series audit fixes', () {
    test(
      'rotated text paints around the anchor, not double-translated',
      () async {
        // rotateAround translates to the pivot; painting absolute (dx,dy)
        // inside it used to land at (cx+dx, cy+dy). Rotated 90°, the
        // text must stay within one text-size of the anchor.
        const size = Size(400, 400);
        final config = ResolvedConfig();
        final ctx = PlotRenderContext(config, const PanZoom(), size);
        final sampled = SampledTextSeries(
          TextSeries(
            text: 'hello world hello',
            position: PlotPoint('0', '0'),
            fontSize: 20,
            rotation: 1.5707963,
          ),
          x: 0,
          y: 0,
        );
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        StaticPlotPainter(
          frame: PlotFrame(revision: 0, series: [sampled]),
          config: config,
          panZoom: const PanZoom(),
          ctx: ctx,
        ).paint(canvas, size);
        final picture = recorder.endRecording();
        final image = await picture.toImage(400, 400);
        addTearDown(image.dispose);
        final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
            .buffer
            .asUint8List();
        var minDistSq = double.infinity;
        for (var y = 0; y < 400; y++) {
          for (var x = 0; x < 400; x++) {
            final o = (y * 400 + x) * 4;
            if (bytes[o] < 128) {
              // ignore: avoid_print
              final dx = x - 200.0;
              final dy = y - 200.0;
              final d = dx * dx + dy * dy;
              if (d < minDistSq) minDistSq = d;
            }
          }
        }
        // Anchor is canvas center (200, 200) for x=y=0. Double-translate
        // would push every glyph ~200px away (dist² ≈ 80000).
        expect(
          minDistSq,
          lessThan(200 * 200),
          reason: 'rotated text must stay near its anchor',
        );
      },
    );

    test('SlopeFieldSeries caps stepCount and initialConditions', () {
      expect(
        () => SlopeFieldSeries(expression: 'y', stepCount: 2001),
        throwsArgumentError,
      );
      expect(
        () => SlopeFieldSeries(
          expression: 'y',
          initialConditions: List.filled(65, Offset.zero),
        ),
        throwsArgumentError,
      );
      expect(
        () => SlopeFieldSeries(expression: 'y', stepCount: 2000),
        returnsNormally,
      );
    });

    test('VectorSeries rejects non-finite/non-positive arrowLength', () {
      expect(
        () => VectorSeries(
          vectors: [VectorItem.at(x: 0, y: 0, dx: 1, dy: 0)],
          arrowLength: double.nan,
        ),
        throwsArgumentError,
      );
      expect(
        () => VectorSeries(
          vectors: [VectorItem.at(x: 0, y: 0, dx: 1, dy: 0)],
          arrowLength: 0,
        ),
        throwsArgumentError,
      );
    });

    test('NumberLineSeries.fromBounds rejects inverted bounds', () {
      expect(
        () => NumberLineSeries.fromBounds(min: 5, max: 1),
        throwsArgumentError,
      );
      expect(
        () => NumberLineSeries.fromBounds(min: 1, max: 5),
        returnsNormally,
      );
    });

    test('HeatmapSeries rejects inverted/non-finite color domain', () {
      expect(
        () => HeatmapSeries(expression: 'x', minZ: 9, maxZ: 0),
        throwsArgumentError,
      );
      expect(
        () => HeatmapSeries(expression: 'x', minZ: double.nan),
        throwsArgumentError,
      );
    });

    test('VectorFieldSeries rejects bad magnitude bounds', () {
      expect(
        () => VectorFieldSeries(
          dxExpression: 'y',
          dyExpression: '-x',
          minMagnitude: 5,
          maxMagnitude: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => VectorFieldSeries(
          dxExpression: 'y',
          dyExpression: '-x',
          minMagnitude: double.nan,
        ),
        throwsArgumentError,
      );
    });

    test('ContourSeries rejects empty expression and bad levels', () {
      expect(() => ContourSeries(expression: ''), throwsArgumentError);
      expect(
        () => ContourSeries(expression: 'x', levels: const [double.nan]),
        throwsArgumentError,
      );
      expect(
        () => ContourSeries(expression: 'x', fillOpacity: 2.0),
        throwsArgumentError,
      );
    });

    test('batch polar sampleCount 0 never feeds NaN thetas', () {
      final parser = MathParser();
      final ctx = _ctx();
      var sawNonFinite = false;
      final sample = BatchSampling.samplePolarSync(
        ctx: ctx,
        series: PolarSeries.family(
          rExpressions: const ['1'],
          thetaMin: '0',
          thetaMax: '6.28',
        ),
        sampleCount: 0,
        evalBatch: (e, xs) {
          if (xs.any((v) => !v.isFinite)) sawNonFinite = true;
          return BatchEvaluationSuccess(parser.evaluateMany(e, xs, const {}));
        },
      );
      expect(sawNonFinite, isFalse);
      expect(sample.curve.points, isNotEmpty);
    });

    test('contour banding is invariant to level order', () async {
      Future<List<int>> renderBytes(List<double> levels) async {
        const size = Size(200, 200);
        final config = ResolvedConfig();
        final ctx = PlotRenderContext(config, const PanZoom(), size);
        final parser = MathParser();
        final sampled = CurveSampling.sampleContour(
          ctx,
          ContourSeries(expression: 'x*x + y*y', levels: levels),
          parser,
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        );
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        StaticPlotPainter(
          frame: PlotFrame(revision: 0, series: [sampled]),
          config: config,
          panZoom: const PanZoom(),
          ctx: ctx,
        ).paint(canvas, size);
        final picture = recorder.endRecording();
        final image = await picture.toImage(200, 200);
        addTearDown(image.dispose);
        return (await image.toByteData(format: ImageByteFormat.rawRgba))!.buffer
            .asUint8List();
      }

      final sorted = await renderBytes(const [1.0, 4.0, 9.0]);
      final shuffled = await renderBytes(const [9.0, 1.0, 4.0]);
      // Single fill color: identical bands must paint identical pixels.
      expect(shuffled, orderedEquals(sorted));
    });

    test('samplePolar points-form throws instead of null-crash', () {
      // Debug builds hit the assert first; release builds hit the
      // ArgumentError below it. Either way the misuse is loud.
      expect(
        () => CurveSampling.samplePolar(
          _ctx(),
          PolarSeries.points(points: [math.Point(0.0, 1.0)]),
          MathParser(),
          PlotParameters.empty,
          holder: CurveCacheHolder(),
        ),
        throwsA(anyOf(isA<AssertionError>(), isA<ArgumentError>())),
      );
    });

    test(
      'sampleFunction multi-expression throws instead of sampling first',
      () {
        expect(
          () => CurveSampling.sampleFunction(
            _ctx(),
            FunctionSeries.family(expressions: const ['x', '2*x']),
            MathParser(),
            PlotParameters.empty,
            holder: CurveCacheHolder(),
          ),
          throwsA(anyOf(isA<AssertionError>(), isA<ArgumentError>())),
        );
      },
    );

    testWidgets('widget path anchors by fractional translation', (
      tester,
    ) async {
      // The canvas path anchors text by edge/center math; the widget
      // path must shift by the same fractions. A bare Align inside the
      // intrinsic-size Positioned is a no-op and left every label
      // top-left-anchored regardless of textAlign.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    TextSeries(
                      text: 'A',
                      position: PlotPoint('0', '0'),
                      textAlign: TextAlign.center,
                      widgetOverlay: true,
                    ),
                  ],
                ),
                textSeriesBuilder: (_, s) => Text(s.text),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final ft = find.byWidgetPredicate(
        (w) =>
            w is FractionalTranslation &&
            w.translation == const Offset(-0.5, -0.5),
      );
      expect(ft, findsOneWidget);
    });

    test('data markers with NaN points render without throwing', () async {
      const size = Size(400, 400);
      final config = ResolvedConfig();
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      // NaN is rejected at DataSeries construction; the sampled frame may
      // still carry NaN (e.g. from transforms), so the renderer gap
      // handling below stays pinned via a valid series + gapped samples.
      final series = DataSeries(
        data: const [Offset(0, 0), Offset(1, 1)],
        showPoints: true,
        showLines: true,
      );
      final sampled = SampledDataSeries(series, const [
        Offset(0, 0),
        Offset(double.nan, double.nan),
        Offset(1, 1),
      ]);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      expect(
        () => StaticPlotPainter(
          frame: PlotFrame(revision: 0, series: [sampled]),
          config: config,
          panZoom: const PanZoom(),
          ctx: ctx,
        ).paint(canvas, size),
        returnsNormally,
      );
      recorder.endRecording();
    });

    test('gapped data does not close/fill across the gap', () async {
      // A NaN gap terminates the polygon: close()/fill must not bridge
      // last→first across missing data.
      const size = Size(400, 400);
      final config = ResolvedConfig();
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      Future<int> countInk(List<Offset> data) async {
        // NaN is rejected at construction; keep the renderer gap contract
        // pinned by pairing a valid series with the (possibly gapped)
        // sampled points, which is what the renderer actually paints.
        final valid = [
          for (final p in data)
            if (p.dx.isFinite && p.dy.isFinite) p,
        ];
        final sampled = SampledDataSeries(
          DataSeries(data: valid, showLines: true, filled: true),
          data,
        );
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        StaticPlotPainter(
          frame: PlotFrame(revision: 0, series: [sampled]),
          config: config,
          panZoom: const PanZoom(),
          ctx: ctx,
        ).paint(canvas, size);
        final picture = recorder.endRecording();
        final image = await picture.toImage(400, 400);
        addTearDown(image.dispose);
        final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
            .buffer
            .asUint8List();
        var count = 0;
        for (var i = 0; i < bytes.length; i += 4) {
          if (bytes[i] < 128) count++;
        }
        return count;
      }

      final solid = await countInk(const [
        Offset(0, 0),
        Offset(1, 0),
        Offset(1, 1),
        Offset(0, 1),
      ]);
      final gapped = await countInk(const [
        Offset(0, 0),
        Offset(double.nan, double.nan),
        Offset(1, 1),
        Offset(0, 1),
      ]);
      // Gapped must render strictly less ink: no closing chord, no fill.
      expect(gapped, lessThan(solid));
    });

    test('parametric defaultLabel uses the index-th pair', () {
      final s = ParametricSeries.family(
        xExpressions: const ['cos(t)', 't'],
        yExpressions: const ['sin(t)', 't*t'],
      );
      expect(s.defaultLabel(0), contains('cos(t)'));
      expect(s.defaultLabel(1), contains('t*t'));
      expect(s.defaultLabel(0), isNot(equals(s.defaultLabel(1))));
    });
  });
}
