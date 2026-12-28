// Repaint-layering tests.
//
// Chrome (background/grid/axes/labels/title) is split into its own painter
// and RepaintBoundary so parameter-only animation frames never re-layout
// tick labels. These tests pin the contracts that make that split safe:
// value equality on PlotRenderContext, field-wise shouldRepaint on both
// painters, the label layout cache, and phase-gated POI extraction — plus
// the acceptance tests: paint-count across a 10-tick parameter animation,
// mouse-move overlay-only repaints, and the composition golden.

import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/core/label_layout_cache.dart';

ResolvedConfig _config() => ResolvedConfig(
  viewport: ViewportSpec(xMin: -10, xMax: 10, yMin: -10, yMax: 10),
);

PlotFrame _frame(int revision) => PlotFrame(
  series: [
    SampledCurveSeries(
      FunctionSeries.family(expressions: const ['x']),
      SampledCurve(
        const [
          SampledPoint(x: -5, y: -5, valid: true),
          SampledPoint(x: 0, y: 0, valid: true),
          SampledPoint(x: 5, y: 5, valid: true),
        ],
        [0],
      ),
    ),
  ],
  revision: revision,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PlotRenderContext value equality', () {
    test('two contexts from equal inputs are == with equal hashCodes', () {
      final config = _config();
      const viewport = PanZoom();
      const size = Size(400, 300);

      final a = PlotRenderContext(config, viewport, size);
      final b = PlotRenderContext(config, viewport, size);

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('contexts from different viewports are not equal', () {
      final config = _config();
      const size = Size(400, 300);

      final a = PlotRenderContext(config, const PanZoom(), size);
      final b = PlotRenderContext(config, const PanZoom(panX: 1.0), size);

      expect(a, isNot(equals(b)));
    });

    test('contexts from different configs are not equal', () {
      const viewport = PanZoom();
      const size = Size(400, 300);

      final a = PlotRenderContext(_config(), viewport, size);
      final b = PlotRenderContext(
        _config().copyWith(grid: PlotGrid.none),
        viewport,
        size,
      );

      expect(a, isNot(equals(b)));
    });
  });

  group('ChromePlotPainter.shouldRepaint', () {
    test('is false across rebuilt-but-unchanged inputs (parameter ticks)', () {
      final config = _config();
      const viewport = PanZoom();
      const size = Size(800, 600);

      final oldPainter = ChromePlotPainter(
        config: config,
        panZoom: viewport,
        ctx: PlotRenderContext(config, viewport, size),
      );
      // A parameter tick rebuilds the widget tree but config / viewport /
      // size are unchanged — a fresh context must compare equal.
      final newPainter = ChromePlotPainter(
        config: config,
        panZoom: viewport,
        ctx: PlotRenderContext(config, viewport, size),
      );

      expect(newPainter.shouldRepaint(oldPainter), isFalse);
    });

    test('is true when the config changes (style / grid edits)', () {
      const viewport = PanZoom();
      const size = Size(800, 600);
      final configA = _config();
      final configB = _config().copyWith(grid: PlotGrid.none);

      final oldPainter = ChromePlotPainter(
        config: configA,
        panZoom: viewport,
        ctx: PlotRenderContext(configA, viewport, size),
      );
      final newPainter = ChromePlotPainter(
        config: configB,
        panZoom: viewport,
        ctx: PlotRenderContext(configB, viewport, size),
      );

      expect(newPainter.shouldRepaint(oldPainter), isTrue);
    });

    test('is true when the viewport changes (pan / zoom)', () {
      final config = _config();
      const size = Size(800, 600);

      final oldPainter = ChromePlotPainter(
        config: config,
        panZoom: const PanZoom(),
        ctx: PlotRenderContext(config, const PanZoom(), size),
      );
      final newPainter = ChromePlotPainter(
        config: config,
        panZoom: const PanZoom(panX: 2.0),
        ctx: PlotRenderContext(config, const PanZoom(panX: 2.0), size),
      );

      expect(newPainter.shouldRepaint(oldPainter), isTrue);
    });
  });

  group('StaticPlotPainter.shouldRepaint', () {
    test('repaints when the frame changes even if inputs are equal', () {
      final config = _config();
      const viewport = PanZoom();
      const size = Size(800, 600);
      final ctx = PlotRenderContext(config, viewport, size);

      final oldPainter = StaticPlotPainter(
        frame: _frame(1),
        config: config,
        panZoom: viewport,
        ctx: ctx,
      );
      final newPainter = StaticPlotPainter(
        frame: _frame(2),
        config: config,
        panZoom: viewport,
        ctx: ctx,
      );

      expect(newPainter.shouldRepaint(oldPainter), isTrue);
    });
  });

  group('LabelLayoutCache', () {
    test('returns the identical laid-out painter for the same key', () {
      final cache = LabelLayoutCache();
      const style = TextStyle(fontSize: 12, color: Color(0xFF111111));

      final first = cache.acquire('1.5', style);
      expect(first.width, greaterThan(0));
      final second = cache.acquire('1.5', style);
      expect(identical(first, second), isTrue);
    });

    test('different text or style misses the cache', () {
      final cache = LabelLayoutCache();
      const styleA = TextStyle(fontSize: 12);
      const styleB = TextStyle(fontSize: 14);

      final base = cache.acquire('2.0', styleA);
      final otherText = cache.acquire('3.0', styleA);
      final otherStyle = cache.acquire('2.0', styleB);

      expect(identical(base, otherText), isFalse);
      expect(identical(base, otherStyle), isFalse);
    });

    test('evicts the least-recently-used entry beyond the bound', () {
      // Small bound so the eviction window is deterministic.
      final cache = LabelLayoutCache(maxEntries: 3);
      const style = TextStyle(fontSize: 10);

      cache.acquire('k0', style);
      final k1Original = cache.acquire('k1', style);
      cache.acquire('k2', style);

      // Cache: [k0, k2, k1]. Three more inserts evict k0, k2, then k1.
      cache.acquire('k3', style);
      cache.acquire('k4', style);
      cache.acquire('k5', style);

      final k1Rebuilt = cache.acquire('k1', style);
      expect(
        identical(k1Original, k1Rebuilt),
        isFalse,
        reason: 'k1 fell off the LRU end and must have been evicted',
      );
      // Still-bounded: k5 (most recent survivor) is a cache hit.
      expect(cache.acquire('k5', style).width, greaterThan(0));
    });
  });

  group('phase-gated POI extraction', () {
    BatchEvaluationResult eval(String expression, List<double> xs) =>
        BatchEvaluationSuccess(xs.map(math.sin).toList(growable: false));

    test('buildPois false yields no interest points on interactive frames', () {
      final config = _config();
      const viewport = PanZoom();
      const size = Size(800, 600);
      final ctx = PlotRenderContext(config, viewport, size);
      final series = FunctionSeries.family(expressions: const ['sin(x)']);

      final withPois = BatchSampling.sampleFunctionSync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalBatch: eval,
      );
      final withoutPois = BatchSampling.sampleFunctionSync(
        ctx: ctx,
        series: series,
        parameters: PlotParameters.empty,
        evalBatch: eval,
        buildPois: false,
      );

      expect(withPois.curve.pois, isNotEmpty);
      expect(withPois.curve.pois.every((p) => p.poiKind != null), isTrue);
      expect(withoutPois.curve.pois, isEmpty);
      // Geometry itself is unaffected.
      expect(withoutPois.curve.points.length, withPois.curve.points.length);
    });
  });

  group('layered repaint acceptance', () {
    // Harness: a real Plot driven by the default sync sampler; T changes
    // per tick without touching spec / viewport / size.
    final rootKey = GlobalKey();

    Widget harness(double t) => _LayeringHarness(t: t, rootKey: rootKey);

    void setHarnessT(WidgetTester tester, double t) => tester
        .state<_LayeringHarnessState>(find.byType(_LayeringHarness))
        .updateT(t);

    List<RenderRepaintBoundary> boundaries(RenderObject root) {
      final out = <RenderRepaintBoundary>[];
      void walk(RenderObject ro) {
        if (ro is RenderRepaintBoundary) out.add(ro);
        ro.visitChildren(walk);
      }

      walk(root);
      return out;
    }

    bool hasPainter(RenderObject root, Type painterType) {
      var found = false;
      void walk(RenderObject ro) {
        if (ro is RenderCustomPaint && ro.painter.runtimeType == painterType) {
          found = true;
        }
        ro.visitChildren(walk);
      }

      walk(root);
      return found;
    }

    /// Returns the DEEPEST repaint boundary whose subtree paints
    /// [painterType]. Every ancestor boundary also "contains" the painter,
    /// so ancestors must be excluded — otherwise the whole plot (which
    /// legitimately changes per tick) would be captured.
    Future<RenderRepaintBoundary?> boundaryWith(
      WidgetTester tester,
      Type painterType,
    ) async {
      final candidates = boundaries(rootKey.currentContext!.findRenderObject()!)
          .where((b) => hasPainter(b, painterType))
          .toList();
      if (candidates.isEmpty) return null;
      for (final candidate in candidates.reversed) {
        var nested = false;
        void walk(RenderObject ro) {
          if (ro != candidate && ro is RenderRepaintBoundary) {
            if (hasPainter(ro, painterType)) nested = true;
            return;
          }
          ro.visitChildren(walk);
        }

        walk(candidate);
        if (!nested) return candidate;
      }
      return null;
    }

    Future<void> drainInitialFrames(WidgetTester tester) async {
      for (var i = 0; i < 20 && tester.binding.hasScheduledFrame; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    testWidgets('parameter-only animation: chrome paints 0 times across '
        'ten ticks; series paints once per tick', (tester) async {
      await tester.pumpWidget(harness(0));
      await drainInitialFrames(tester);

      final chrome = await boundaryWith(tester, ChromePlotPainter);
      final staticLayer = await boundaryWith(tester, StaticPlotPainter);
      expect(chrome, isNotNull, reason: 'chrome boundary must exist');
      expect(staticLayer, isNotNull, reason: 'series boundary must exist');

      // PERFORMANCE contract ground truth: actual paint recordings via
      // the painters' test-only taps. Pixel equality alone cannot
      // distinguish "never repainted" from "repainted with identical
      // output".
      var chromePaints = 0;
      var seriesPaints = 0;
      ChromePlotPainter.debugOnPaint = () => chromePaints++;
      StaticPlotPainter.debugOnPaint = () => seriesPaints++;
      addTearDown(() {
        ChromePlotPainter.debugOnPaint = null;
        StaticPlotPainter.debugOnPaint = null;
      });

      // VISUAL stability contract: chrome output bytes stay identical.
      Future<Uint8List?> snap(RenderRepaintBoundary boundary) =>
          tester.binding.runAsync<Uint8List?>(() async {
            final img = await boundary.toImage(pixelRatio: 1);
            final data = await img.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            return data?.buffer.asUint8List();
          });

      final chromeBaseline = await snap(chrome!);
      var staticBaseline = await snap(staticLayer!);
      expect(chromeBaseline, isNotNull);
      expect(staticBaseline, isNotNull);

      var seriesRepaints = 0;

      for (var tick = 1; tick <= 10; tick++) {
        setHarnessT(tester, tick * 0.5);
        // One pump runs the triggering build; a second drains the
        // interactive resample (which lands one frame after the build) so
        // every tick is measured at rest.
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));

        final chromeNow = await snap(chrome);
        expect(
          listEquals(chromeNow, chromeBaseline),
          isTrue,
          reason:
              'grid / axes / labels are T-independent and must not '
              're-render on parameter tick $tick',
        );

        final nextStatic = await snap(staticLayer);
        if (!listEquals(nextStatic, staticBaseline)) {
          seriesRepaints++;
          staticBaseline = nextStatic;
        }
      }

      expect(seriesRepaints, 10, reason: 'series geometry changes per tick');
      // The performance assertions proper.
      expect(
        chromePaints,
        0,
        reason: 'chrome must not repaint on parameter ticks',
      );
      expect(
        seriesPaints,
        10,
        reason: 'the series painter records exactly once per tick',
      );
    });

    testWidgets('mouse move repaints only the overlay layer', (tester) async {
      await tester.pumpWidget(harness(1));
      await drainInitialFrames(tester);

      final chrome = await boundaryWith(tester, ChromePlotPainter);
      final staticLayer = await boundaryWith(tester, StaticPlotPainter);
      final overlay = await boundaryWith(tester, InteractiveOverlayPainter);
      expect(chrome, isNotNull);
      expect(staticLayer, isNotNull);
      expect(overlay, isNotNull, reason: 'overlay boundary must exist');

      Future<Uint8List?> snap(RenderRepaintBoundary boundary) =>
          tester.binding.runAsync<Uint8List?>(() async {
            final img = await boundary.toImage(pixelRatio: 1);
            final data = await img.toByteData(format: ui.ImageByteFormat.png);
            return data?.buffer.asUint8List();
          });

      final chromeBefore = await snap(chrome!);
      final staticBefore = await snap(staticLayer!);
      final overlayBefore = await snap(overlay!);

      var chromePaints = 0;
      var seriesPaints = 0;
      var overlayPaints = 0;
      ChromePlotPainter.debugOnPaint = () => chromePaints++;
      StaticPlotPainter.debugOnPaint = () => seriesPaints++;
      InteractiveOverlayPainter.debugOnPaint = () => overlayPaints++;
      addTearDown(() {
        ChromePlotPainter.debugOnPaint = null;
        StaticPlotPainter.debugOnPaint = null;
        InteractiveOverlayPainter.debugOnPaint = null;
      });

      // Hover over the plot area: crosshair + snap signals fire.
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(find.byType(Plot))),
      );
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));

      expect(
        listEquals(await snap(chrome), chromeBefore),
        isTrue,
        reason: 'cursor movement must not re-render the chrome layer',
      );
      expect(
        listEquals(await snap(staticLayer), staticBefore),
        isTrue,
        reason: 'cursor movement must not re-render the series layer',
      );
      expect(
        listEquals(await snap(overlay), overlayBefore),
        isFalse,
        reason:
            'the overlay (crosshair/snap marker) must be the only '
            'layer that re-renders on cursor movement',
      );
      // Paint-count ground truth for all three layers.
      expect(chromePaints, 0, reason: 'chrome must not repaint on hover');
      expect(seriesPaints, 0, reason: 'series must not repaint on hover');
      expect(
        overlayPaints,
        greaterThanOrEqualTo(1),
        reason: 'only the overlay paints while the cursor moves',
      );
    });

    testWidgets(
      'multi-series animation keeps a static dashed guide out of repaint',
      (tester) async {
        await tester.pumpWidget(const _MultiSeriesLayeringHarness(t: 1));
        await drainInitialFrames(tester);

        final paints = <int, int>{};
        StaticPlotPainter.debugOnPaintSeries = (index) {
          if (index != null) paints[index] = (paints[index] ?? 0) + 1;
        };
        addTearDown(() => StaticPlotPainter.debugOnPaintSeries = null);

        for (var tick = 2; tick <= 7; tick++) {
          tester
              .state<_MultiSeriesLayeringHarnessState>(
                find.byType(_MultiSeriesLayeringHarness),
              )
              .updateT(tick.toDouble());
          await tester.pump(const Duration(milliseconds: 16));
          await tester.pump(const Duration(milliseconds: 16));
        }

        expect(
          paints[0] ?? 0,
          0,
          reason: 'the unchanged dashed guide must retain its layer',
        );
        expect(
          paints[1] ?? 0,
          greaterThanOrEqualTo(6),
          reason: 'the animated sibling must continue repainting',
        );
      },
    );

    testWidgets('composition golden pins the layered output', (tester) async {
      await tester.pumpWidget(harness(1));
      await drainInitialFrames(tester);

      await expectLater(
        find.byType(Plot),
        matchesGoldenFile('goldens/repaint_layering_composite.png'),
      );
      // Text is drawn a little differently on every platform.
    }, skip: !Platform.isLinux);
  });
}

/// Mounts once; parameter ticks go through setState so the surrounding
/// MaterialApp / Navigator never re-layers between frames.
class _LayeringHarness extends StatefulWidget {
  const _LayeringHarness({required this.t, required this.rootKey});

  final double t;
  final Key rootKey;

  @override
  State<_LayeringHarness> createState() => _LayeringHarnessState();
}

class _LayeringHarnessState extends State<_LayeringHarness> {
  late double _t = widget.t;

  void updateT(double t) => setState(() => _t = t);

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: RepaintBoundary(
          key: widget.rootKey,
          child: SizedBox(
            width: 400,
            height: 300,
            child: Plot(
              spec: PlotSpec(
                series: [
                  FunctionSeries.family(expressions: ['sin(T*x)']),
                ],
              ),
              // Fixed bounds: a fitted plot rewrites
              // its resolved viewport after every sample, which is a
              // LEGITIMATE chrome change. The zero-repaint contract under
              // parameter animation only holds for fixed-viewport plots.
              viewport: const ViewportSpec(
                lockAspectRatio: true,
                xMin: -10,
                xMax: 10,
                yMin: -10,
                yMax: 10,
              ),
              parameters: PlotParameters({'T': _t}),
            ),
          ),
        ),
      ),
    ),
  );
}

class _MultiSeriesLayeringHarness extends StatefulWidget {
  const _MultiSeriesLayeringHarness({required this.t});

  final double t;

  @override
  State<_MultiSeriesLayeringHarness> createState() =>
      _MultiSeriesLayeringHarnessState();
}

class _MultiSeriesLayeringHarnessState
    extends State<_MultiSeriesLayeringHarness> {
  late double _t = widget.t;
  late final PolarSeries _guide = PolarSeries(
    rExpression: 'sin(5 / 6 * theta)',
    thetaMax: '12 * pi',
    color: const Color(0x80757575),
    dashPattern: const [4, 4],
  );

  void updateT(double t) => setState(() => _t = t);

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 400,
          height: 300,
          child: Plot(
            spec: PlotSpec(
              series: [
                _guide,
                PolarSeries(
                  rExpression: 'sin(5 / 6 * theta)',
                  thetaMax: '$_t',
                  color: Colors.indigo,
                  lineWidth: 3.5,
                ),
              ],
            ),
            viewport: const ViewportSpec(
              xMin: -1.5,
              xMax: 1.5,
              yMin: -1.5,
              yMax: 1.5,
            ),
          ),
        ),
      ),
    ),
  );
}
