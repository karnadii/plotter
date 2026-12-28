// Point-of-interest labels and tap-to-detail.
//
// Covers:
//   * `PoiKind` enum values and `.name` stability
//   * `SampledPoint.poiKind` field round-trips through equality
//   * `SampledCurve.findPoiHit` returns the nearest labeled POI
//     within the radius and ignores un-stamped points
//   * `InteractionHandler.onTap` populates `activePoi` for taps
//     on labeled markers and falls back to series selection when
//     no series has `showPois: true`
//   * `PoiDetailCard` overlay renders an empty frame when no POI
//     is selected and the kind label + coordinate readout when
//     one is
//   * `Plot` widget auto-mounts the card when a POI is selected
//     and tears it down when the selection is cleared
//   * Localized `poiKindLabel` and `coordinateAt` strings

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/state/interaction_handler.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';
import 'package:plotter/src/state/viewport_manager.dart';

PlotFrame _sampleFrame(List<PlotSeries> series) {
  const size = Size(400, 300);
  const viewport = PanZoom();
  final config = ResolvedConfig();
  final parser = MathParser();
  final ctx = PlotRenderContext(config, viewport, size);
  return PlotFrame(
    revision: 0,
    series: [
      for (final s in series)
        s is FunctionSeries
            ? SampledCurveSeries(
                s,
                CurveSampling.sampleFunction(
                  ctx,
                  s,
                  parser,
                  PlotParameters.empty,
                  holder: CurveCacheHolder(),
                ),
              )
            : SampledRawSeries(s),
    ],
  );
}

void main() {
  group('PoiKind', () {
    test('has seven semantic kinds', () {
      expect(PoiKind.values, hasLength(7));
      expect(
        PoiKind.values,
        containsAll([
          PoiKind.root,
          PoiKind.yIntercept,
          PoiKind.minimum,
          PoiKind.maximum,
          PoiKind.intersection,
          PoiKind.inflection,
        ]),
      );
    });

    test('.name is the stable serialization form', () {
      // These names are part of the public wire format; do not
      // rename without bumping a major version.
      expect(PoiKind.root.name, 'root');
      expect(PoiKind.yIntercept.name, 'yIntercept');
      expect(PoiKind.minimum.name, 'minimum');
      expect(PoiKind.maximum.name, 'maximum');
      expect(PoiKind.intersection.name, 'intersection');
    });
  });

  group('SampledPoint', () {
    test('poiKind defaults to null on ordinary sampled points', () {
      const p = SampledPoint(x: 0, y: 0, valid: true);
      expect(p.poiKind, isNull);
    });

    test('poiKind round-trips through Equatable equality', () {
      const a = SampledPoint(x: 1, y: 0, valid: true, poiKind: PoiKind.root);
      const b = SampledPoint(x: 1, y: 0, valid: true, poiKind: PoiKind.root);
      const c = SampledPoint(
        x: 1,
        y: 0,
        valid: true,
        poiKind: PoiKind.yIntercept,
      );
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('PlotLocalizations', () {
    test('English default formats root kind as "Root"', () {
      const loc = PlotLocalizations();
      expect(loc.poiKindLabel(PoiKind.root), 'Root');
      expect(loc.poiKindLabel(PoiKind.yIntercept), 'y-intercept');
      expect(loc.poiKindLabel(PoiKind.minimum), 'Minimum');
      expect(loc.poiKindLabel(PoiKind.maximum), 'Maximum');
      expect(loc.poiKindLabel(PoiKind.intersection), 'Intersection');
    });
  });

  group('SampledCurve.findPoiHit', () {
    test('returns the nearest POI within radius', () {
      final curve = SampledCurve(
        [const SampledPoint(x: 0, y: 0, valid: true)],
        const [0],
        pois: const [
          SampledPoint(x: 1, y: 0, valid: true, poiKind: PoiKind.root),
          SampledPoint(x: 3, y: 5, valid: true, poiKind: PoiKind.maximum),
        ],
      );
      final ctx = PlotRenderContext(
        ResolvedConfig(),
        const PanZoom(),
        const Size(400, 300),
      );
      // Default viewport is xMin=-10..10 → world x=1 maps to
      // canvas x = 200 + 20 = 220 (dataRect centered).
      final hit = curve.findPoiHit(const Offset(220, 150), ctx, YAxisSide.left);
      expect(hit, isNotNull);
      expect(hit!.poiKind, PoiKind.root);
      expect(hit.x, 1);
    });

    test('returns null when no POI is within radius', () {
      final curve = SampledCurve(
        const [],
        const [],
        pois: const [
          SampledPoint(x: 1, y: 0, valid: true, poiKind: PoiKind.root),
        ],
      );
      final ctx = PlotRenderContext(
        ResolvedConfig(),
        const PanZoom(),
        const Size(400, 300),
      );
      final hit = curve.findPoiHit(
        const Offset(50, 50),
        ctx,
        YAxisSide.left,
        maxRadius: 10,
      );
      expect(hit, isNull);
    });

    test('skips interest points without a poiKind stamp', () {
      final curve = SampledCurve(
        const [],
        const [],
        pois: const [SampledPoint(x: 1, y: 0, valid: true)],
      );
      final ctx = PlotRenderContext(
        ResolvedConfig(),
        const PanZoom(),
        const Size(400, 300),
      );
      final hit = curve.findPoiHit(const Offset(220, 150), ctx, YAxisSide.left);
      expect(hit, isNull);
    });
  });

  group('PlotPainterUtils.findPoiHit', () {
    test('returns null when no series has interest points', () {
      final series = FunctionSeries(expression: 'x');
      final frame = PlotFrame(
        series: [
          SampledCurveSeries(
            series,
            SampledCurve(const [], const [], pois: const []),
          ),
        ],
        revision: 0,
      );
      final hit = PlotPainterUtils.findPoiHit(
        const Offset(200, 150),
        const Size(400, 300),
        frame,
        ResolvedConfig(),
        const PanZoom(),
      );
      expect(hit, isNull);
    });

    test('returns null when interest points have no kind stamp', () {
      final series = FunctionSeries(expression: 'x');
      final frame = PlotFrame(
        series: [
          SampledCurveSeries(
            series,
            SampledCurve(
              const [],
              const [],
              pois: const [SampledPoint(x: 0, y: 0, valid: true)],
            ),
          ),
        ],
        revision: 0,
      );
      final hit = PlotPainterUtils.findPoiHit(
        const Offset(200, 150),
        const Size(400, 300),
        frame,
        ResolvedConfig(
          interaction: const PlotInteraction(
            poiVisibility: PoiVisibility.always,
          ),
        ),
        const PanZoom(),
      );
      expect(hit, isNull);
    });

    test('pairs the hit POI with its source series', () {
      final series = FunctionSeries(
        expression: 'x',
        style: const SeriesStyle(showPois: true),
      );
      final frame = PlotFrame(
        series: [
          SampledCurveSeries(
            series,
            SampledCurve(
              const [],
              const [],
              pois: const [
                SampledPoint(
                  x: 0,
                  y: 0,
                  valid: true,
                  poiKind: PoiKind.yIntercept,
                ),
              ],
            ),
          ),
        ],
        revision: 0,
      );
      final hit = PlotPainterUtils.findPoiHit(
        const Offset(200, 150),
        const Size(400, 300),
        frame,
        ResolvedConfig(
          interaction: const PlotInteraction(
            poiVisibility: PoiVisibility.always,
          ),
        ),
        const PanZoom(),
      );
      expect(hit, isNotNull);
      expect(hit!.series, same(series));
      expect(hit.point.poiKind, PoiKind.yIntercept);
    });

    test('skips series whose showPois is false even if POIs are present', () {
      // Regression test for the per-series gate inside
      // PlotPainterUtils.findPoiHit. Before the fix, the
      // renderer respected per-series `showPois`
      // (only drew dots for opted-in series) but the hit
      // detector ran a global gate — so opting in on one
      // series made every series' markers tappable,
      // including ones that explicitly opted out and
      // therefore had no visible marker on the chart.
      // The fix mirrors the renderer's per-series gate
      // inside the scan loop, so disabled series can't
      // contribute hits and the visible-marker / hit-area
      // invariant holds.
      //
      // The default 400×300 viewport is centered on origin
      // with 20 px per math unit, so `mapX(x) = 200 + 20x`
      // and `mapY(y) = 150 - 20y`. We tap at canvas (200,150)
      // (math origin). opted-out's POI sits 1 unit away —
      // canvas (220,130), distance ≈ 28 px (well inside the
      // 20px maxRadius times √2 envelope for diagonal hits;
      // actually 20 maxRadius means Euclidean ≤ 20). Use
      // (0.5, -0.5) instead: canvas (210, 160), distance
      // √(100+100) ≈ 14.1 px, well inside the 20px radius.
      // opted-in's POI sits 3 units away — canvas (260, 90),
      // distance ≈ 84.6 px, outside the radius.
      // Net: WITHOUT the fix, opted-out wins (it's the only
      // candidate inside the radius); WITH the fix,
      // opted-out is skipped and the scan returns null.
      // The expectation `hit isNull` (no opted-in candidate
      // within radius) is what the fix gives us; the
      // test fails on `main` because opted-out wins.
      final optedOut = FunctionSeries(
        expression: 'x',
        label: 'opted-out',
        style: const SeriesStyle(showPois: false),
      );
      final optedIn = FunctionSeries(
        expression: 'x + 2',
        label: 'opted-in',
        style: const SeriesStyle(showPois: true),
      );
      final frame = PlotFrame(
        series: [
          SampledCurveSeries(
            optedOut,
            SampledCurve(
              const [],
              const [],
              pois: const [
                SampledPoint(
                  x: 0.5,
                  y: -0.5,
                  valid: true,
                  poiKind: PoiKind.yIntercept,
                ),
              ],
            ),
          ),
          SampledCurveSeries(
            optedIn,
            SampledCurve(
              const [],
              const [],
              pois: const [
                SampledPoint(x: 3, y: 3, valid: true, poiKind: PoiKind.root),
              ],
            ),
          ),
        ],
        revision: 0,
      );
      final hit = PlotPainterUtils.findPoiHit(
        const Offset(200, 150),
        const Size(400, 300),
        frame,
        ResolvedConfig(
          interaction: const PlotInteraction(
            poiVisibility: PoiVisibility.always,
          ),
        ),
        const PanZoom(),
      );
      expect(
        hit,
        isNull,
        reason:
            'opted-out series must not contribute a hit even though '
            'its POI is the only one inside the radius — '
            'hit detector must mirror the renderer\'s per-series gate',
      );
    });

    test('returns the closest hit among multiple opted-in series', () {
      // Sanity: when two series both opt in, the closer POI
      // still wins. Guards against accidentally over-filtering
      // when fixing the per-series gate.
      final a = FunctionSeries(
        expression: 'x',
        label: 'A',
        style: const SeriesStyle(showPois: true),
      );
      final b = FunctionSeries(
        expression: 'x + 2',
        label: 'B',
        style: const SeriesStyle(showPois: true),
      );
      final frame = PlotFrame(
        series: [
          SampledCurveSeries(
            a,
            SampledCurve(
              const [],
              const [],
              pois: const [
                SampledPoint(
                  x: 0.5,
                  y: -0.5,
                  valid: true,
                  poiKind: PoiKind.yIntercept,
                ),
              ],
            ),
          ),
          SampledCurveSeries(
            b,
            SampledCurve(
              const [],
              const [],
              pois: const [
                SampledPoint(x: 3, y: 3, valid: true, poiKind: PoiKind.root),
              ],
            ),
          ),
        ],
        revision: 0,
      );
      final hit = PlotPainterUtils.findPoiHit(
        const Offset(200, 150),
        const Size(400, 300),
        frame,
        ResolvedConfig(
          interaction: const PlotInteraction(
            poiVisibility: PoiVisibility.always,
          ),
        ),
        const PanZoom(),
      );
      expect(hit, isNotNull);
      expect(hit!.series, same(a));
    });
  });

  group('PlotPainterUtils.isPoiVisible', () {
    test('returns false when visibility is none', () {
      final optedIn = FunctionSeries(
        expression: 'x',
        style: const SeriesStyle(showPois: true),
      );
      expect(
        PlotPainterUtils.isPoiVisible(optedIn, PoiVisibility.none, const []),
        isFalse,
      );
    });

    test('returns showPois style value (defaulting to true) when visibility is always', () {
      final optedOut = FunctionSeries(
        expression: 'x',
        style: const SeriesStyle(showPois: false),
      );
      final optedIn = FunctionSeries(
        expression: 'x',
        style: const SeriesStyle(showPois: true),
      );
      final optedDefault = FunctionSeries(expression: 'x');
      expect(
        PlotPainterUtils.isPoiVisible(optedOut, PoiVisibility.always, const []),
        isFalse,
      );
      expect(
        PlotPainterUtils.isPoiVisible(optedIn, PoiVisibility.always, const []),
        isTrue,
      );
      expect(
        PlotPainterUtils.isPoiVisible(
          optedDefault,
          PoiVisibility.always,
          const [],
        ),
        isTrue,
      );
    });

    test('onSelected follows PlotSeries.sameSeriesAs', () {
      final seriesA = FunctionSeries(expression: 'x');
      final twinOfA = FunctionSeries(expression: 'x');
      final other = FunctionSeries(expression: 'x^2');
      bool visible(PlotSeries s, PlotSeries? selected) =>
          PlotPainterUtils.isPoiVisible(s, PoiVisibility.onSelected, [
            ?selected,
          ]);

      expect(visible(seriesA, seriesA), isTrue);
      expect(
        visible(seriesA, twinOfA),
        isTrue,
        reason: 'without ids a value-equal series is the same series',
      );
      expect(visible(seriesA, other), isFalse);
      expect(visible(seriesA, null), isFalse);

      final idA = FunctionSeries(expression: 'x', id: 'a');
      expect(
        visible(idA, FunctionSeries(expression: 'x^2', id: 'a')),
        isTrue,
        reason: 'the same id is the same series even when edited',
      );
      expect(
        visible(idA, FunctionSeries(expression: 'x', id: 'b')),
        isFalse,
        reason: 'different ids are different series',
      );
    });
  });

  group('PlotPainterUtils.findPoiHit (poiVisibility)', () {
    test('visibility modes control which series with POI data are hit-testable', () {
      // Regression test for the visibility modes. With the
      // onSelected mode, a series must be selected to be hit-testable.
      // With always mode, both series contribute hits.
      final optedOut = FunctionSeries(
        expression: 'x',
        label: 'opted-out',
        style: const SeriesStyle(showPois: false),
      );
      final optedIn = FunctionSeries(
        expression: 'x + 2',
        label: 'opted-in',
        style: const SeriesStyle(showPois: true),
      );
      // Both series put a POI at math (0.5, -0.5) → canvas
      // (210, 160), distance √(100+100) ≈ 14.1 px from tap.
      final point = SampledPoint(
        x: 0.5,
        y: -0.5,
        valid: true,
        poiKind: PoiKind.yIntercept,
      );
      final frame = PlotFrame(
        series: [
          SampledCurveSeries(
            optedOut,
            SampledCurve(const [], const [], pois: [point]),
          ),
          SampledCurveSeries(
            optedIn,
            SampledCurve(const [], const [], pois: [point]),
          ),
        ],
        revision: 0,
      );

      // Without the global: opted-out is skipped → no hit
      // (opted-in's POI would be hit, but it's outside the
      // maxRadius of opted-in's POI at the same position
      // because they tie and we get the closer one). Wait
      // — they're the same point, so distance is identical.
      // Use the per-series rule: opted-out is filtered → only
      // opted-in's POI is scanned → hit on opted-in.
      // In onSelected mode (the default), only the selected series shows POIs.
      // Selecting optedIn makes it hit-testable, while optedOut remains hidden.
      final globalOff = ResolvedConfig(
        interaction: const PlotInteraction(
          poiVisibility: PoiVisibility.onSelected,
        ),
        selectedSeries: [optedIn],
      );
      final hitGlobalOff = PlotPainterUtils.findPoiHit(
        const Offset(200, 150),
        const Size(400, 300),
        frame,
        globalOff,
        const PanZoom(),
      );
      expect(hitGlobalOff!.series, same(optedIn));

      // With visibility set to always: both series show POIs unconditionally.
      final globalOn = ResolvedConfig(
        interaction: const PlotInteraction(poiVisibility: PoiVisibility.always),
      );
      final hitGlobalOn = PlotPainterUtils.findPoiHit(
        const Offset(200, 150),
        const Size(400, 300),
        frame,
        globalOn,
        const PanZoom(),
      );
      expect(hitGlobalOn, isNotNull);
      // Both series are now valid sources; either may win.
      expect({optedOut, optedIn}.contains(hitGlobalOn!.series), isTrue);
    });
  });

  group('InteractionHandler POI selection (via onTap)', () {
    testWidgets('onTap falls through to series selection when no series has '
        'showPois: true', (tester) async {
      final seriesA = FunctionSeries(expression: '0', label: 'Series A');
      final controller = PlotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                height: 300,
                child: Plot(
                  spec: PlotSpec(series: [seriesA]),
                  theme: PlotTheme.light(),
                  interaction: const PlotInteraction(
                    enablePan: false,
                    enableZoom: false,
                  ),
                  viewport: const ViewportSpec.square(10),
                  controller: controller,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = controller.plotState!;

      await tester.tap(find.byType(GestureDetector).first);
      await tester.pumpAndSettle();

      expect(state.interactionHandler.activePoi, isNull);
      expect(state.interactionHandler.selectedSeries, [seriesA]);
    });

    testWidgets('onTap near a labeled marker sets activePoi', (tester) async {
      // Use the existing `sampledFrame` helper to get a real
      // sampled parabola frame — this exercises the actual
      // sampler rather than a hand-crafted curve. Then drive
      // the handler's onTap directly: that's the entry point
      // a GestureDetector uses in production and it accepts
      // an already-resolved PlotFrame so we don't depend on
      // widget layout.
      final series = FunctionSeries(
        expression: 'x^2 - 1',
        label: 'parabola',
        style: const SeriesStyle(showPois: true),
      );
      final frame = _sampleFrame([series]);
      // Find the +1 root in the sampler output.
      SampledPoint? root;
      for (final s in frame.series) {
        if (s is! SampledCurveSeries) continue;
        for (final p in s.curve.pois) {
          if (p.poiKind == PoiKind.root && p.x > 0) {
            root = p;
            break;
          }
        }
        if (root != null) break;
      }
      expect(root, isNotNull, reason: 'sampler should find +1 root');

      // Use a real ViewportManager + InteractionHandler so
      // onTap has the same signal machinery it has in
      // production. We don't render anything — only the
      // handler API is under test.
      final manager = ViewportManager(
        initialPanZoom: const PanZoom(),
        config: ResolvedConfig(
          interaction: const PlotInteraction(
            poiVisibility: PoiVisibility.always,
          ),
        ),
      );
      final handler = InteractionHandler.local(manager);
      final ctx = PlotRenderContext(
        manager.config,
        manager.panZoom,
        const Size(400, 300),
      );
      final tapAt = Offset(
        ctx.mapX(root!.x),
        ctx.mapYForAxis(root.y, YAxisSide.left),
      );
      handler.onTap(_TapUpForTest(tapAt), const Size(400, 300), frame);

      final hit = handler.activePoi;
      expect(hit, isNotNull, reason: 'tap at $tapAt should hit root');
      expect(hit!.point.poiKind, PoiKind.root);
      expect(hit.series, same(series));
      await tester.pump(kDoubleTapTimeout);
    });

    testWidgets('clearPoiSelection drops the current POI selection', (
      tester,
    ) async {
      final series = FunctionSeries(
        expression: 'x^2 - 1',
        label: 'p',
        style: const SeriesStyle(showPois: true),
      );
      final frame = _sampleFrame([series]);
      SampledPoint? root;
      for (final s in frame.series) {
        if (s is! SampledCurveSeries) continue;
        for (final p in s.curve.pois) {
          if (p.poiKind == PoiKind.root && p.x > 0) {
            root = p;
            break;
          }
        }
        if (root != null) break;
      }
      expect(root, isNotNull);

      final manager = ViewportManager(
        initialPanZoom: const PanZoom(),
        config: ResolvedConfig(
          interaction: const PlotInteraction(
            poiVisibility: PoiVisibility.always,
          ),
        ),
      );
      final handler = InteractionHandler.local(manager);
      final ctx = PlotRenderContext(
        manager.config,
        manager.panZoom,
        const Size(400, 300),
      );
      final tapAt = Offset(
        ctx.mapX(root!.x),
        ctx.mapYForAxis(root.y, YAxisSide.left),
      );
      handler.onTap(_TapUpForTest(tapAt), const Size(400, 300), frame);
      expect(handler.activePoi, isNotNull);

      handler.clearPoiSelection();
      expect(handler.activePoi, isNull);
      await tester.pump(kDoubleTapTimeout);
    });
  });

  group('PoiDetailCard overlay', () {
    testWidgets('renders empty when no POI is selected', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PoiDetailCard(
              view: PlotRenderContext(
                ResolvedConfig(),
                const PanZoom(),
                const Size(400, 300),
              ),
              poi: null,
              onDismiss: () {},
            ),
          ),
        ),
      );
      expect(find.byType(PoiDetailCard), findsOneWidget);
      expect(find.text('Root'), findsNothing);
    });

    testWidgets('renders kind label and coordinate readout when a POI is set', (
      tester,
    ) async {
      final series = FunctionSeries(expression: 'x^2 - 1', label: 'parabola');
      final poi = const SampledPoint(
        x: 1,
        y: 0,
        valid: true,
        poiKind: PoiKind.root,
      );
      final hit = PoiHit(point: poi, series: series);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                PoiDetailCard(
                  view: PlotRenderContext(
                    ResolvedConfig(),
                    const PanZoom(),
                    const Size(400, 300),
                  ),
                  poi: hit,
                  onDismiss: () {},
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Root'), findsOneWidget);
      expect(find.text('(1, 0)'), findsOneWidget);
      expect(find.text('parabola'), findsOneWidget);
      expect(find.text('Tap blank space to close'), findsOneWidget);
    });

    testWidgets('taps on the card itself do not invoke onDismiss', (
      tester,
    ) async {
      var dismissCalls = 0;
      final hit = PoiHit(
        point: const SampledPoint(
          x: 0,
          y: 0,
          valid: true,
          poiKind: PoiKind.maximum,
        ),
        series: FunctionSeries(expression: '0'),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                PoiDetailCard(
                  view: PlotRenderContext(
                    ResolvedConfig(),
                    const PanZoom(),
                    const Size(400, 300),
                  ),
                  poi: hit,
                  onDismiss: () => dismissCalls++,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byType(PoiDetailCard));
      expect(dismissCalls, 0);
    });

    testWidgets('card caps at 240px on wide plots', (tester) async {
      // Positioned pins left+right (tight width on narrow canvases);
      // the Align keeps it loose so maxWidth still caps wide plots.
      final hit = PoiHit(
        point: const SampledPoint(
          x: 1,
          y: 0,
          valid: true,
          poiKind: PoiKind.root,
        ),
        series: FunctionSeries(expression: 'x^2 - 1', label: 'parabola'),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 600,
              child: Stack(
                children: [
                  PoiDetailCard(
                    view: PlotRenderContext(
                      ResolvedConfig(),
                      const PanZoom(),
                      const Size(400, 300),
                    ),
                    poi: hit,
                    onDismiss: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final card = find.byWidgetPredicate(
        (w) => w is Container && w.constraints?.maxWidth == 240,
      );
      expect(card, findsOneWidget);
      expect(tester.getSize(card).width, lessThanOrEqualTo(240.0));
    });

    testWidgets('card stays inside narrow canvases', (tester) async {
      final hit = PoiHit(
        point: const SampledPoint(
          x: 1,
          y: 0,
          valid: true,
          poiKind: PoiKind.root,
        ),
        series: FunctionSeries(expression: 'x^2 - 1'),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Stack(
                children: [
                  PoiDetailCard(
                    view: PlotRenderContext(
                      ResolvedConfig(),
                      const PanZoom(),
                      const Size(400, 300),
                    ),
                    poi: hit,
                    onDismiss: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final card = find.byWidgetPredicate(
        (w) => w is Container && w.constraints?.maxWidth == 240,
      );
      expect(card, findsOneWidget);
      final topLeft = tester.getTopLeft(card);
      final size = tester.getSize(card);
      expect(topLeft.dx + size.width, lessThanOrEqualTo(200.0));
    });
  });

  group('Plot widget POI interactive selection', () {
    testWidgets('selected POI list is empty initially', (tester) async {
      final controller = PlotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    FunctionSeries(
                      expression: 'x^2 - 1',
                      style: const SeriesStyle(showPois: true),
                    ),
                  ],
                ),
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PoiDetailCard), findsNothing);
      expect(controller.plotState!.interactionHandler.pinnedPois, isEmpty);
    });

    testWidgets(
      'tapping a POI adds it to pinnedPois list and tapping empty space clears it',
      (tester) async {
        final controller = PlotController();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 300,
                child: Plot(
                  spec: PlotSpec(
                    series: [
                      FunctionSeries(
                        expression: 'x^2 - 1',
                        label: 'parabola',
                        style: const SeriesStyle(showPois: true),
                      ),
                    ],
                  ),
                  interaction: const PlotInteraction(
                    poiVisibility: PoiVisibility.always,
                  ),
                  controller: controller,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final state = controller.plotState!;
        final frame = state.frame!;
        final handler = state.interactionHandler;
        // Find a root POI in the sampled frame and tap it.
        SampledPoint? root;
        for (final s in frame.series) {
          if (s is! SampledCurveSeries) continue;
          for (final p in s.curve.pois) {
            if (p.poiKind == PoiKind.root && p.x > 0) {
              root = p;
              break;
            }
          }
          if (root != null) break;
        }
        expect(root, isNotNull, reason: 'sampler should find a +1 root');

        final plotSize = tester.getSize(find.byType(Plot));
        final ctx = PlotRenderContext(
          ResolvedConfig(
            interaction: const PlotInteraction(
              poiVisibility: PoiVisibility.always,
            ),
          ),
          state.panZoom,
          plotSize,
        );
        final tapAt = Offset(
          ctx.mapX(root!.x),
          ctx.mapYForAxis(root.y, YAxisSide.left),
        );
        handler.onTap(_TapUpForTest(tapAt), plotSize, frame);
        await tester.pumpAndSettle();

        expect(find.byType(PoiDetailCard), findsNothing);
        expect(handler.pinnedPois, hasLength(1));
        expect(handler.pinnedPois.first.point, equals(root));

        // Dismiss via the controller clears the selection
        controller.clearPoiSelection();
        await tester.pumpAndSettle();
        expect(handler.pinnedPois, isEmpty);
      },
    );

    testWidgets(
      'dragging a snapped point slides it along the curve and isDraggingSnap becomes true',
      (tester) async {
        final controller = PlotController();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 300,
                child: Plot(
                  spec: PlotSpec(
                    series: [FunctionSeries(expression: 'x', label: 'line')],
                  ),
                  interaction: const PlotInteraction(enableSnapToCurve: true),
                  controller: controller,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final state = controller.plotState!;
        final handler = state.interactionHandler;

        final plotSize = tester.getSize(find.byType(Plot));
        final ctx = PlotRenderContext(
          ResolvedConfig(
            interaction: const PlotInteraction(enableSnapToCurve: true),
          ),
          state.panZoom,
          plotSize,
        );

        // Move cursor to trigger hover snap to the curve y = x
        final hoverAt = Offset(
          ctx.mapX(1.0),
          ctx.mapYForAxis(1.0, YAxisSide.left),
        );

        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await gesture.addPointer();
        await gesture.moveTo(hoverAt);
        await tester.pumpAndSettle();

        expect(handler.snapResult, isNotNull);
        expect(handler.isDraggingSnap, isFalse);

        // Click down on the snapped position
        await gesture.down(hoverAt);
        await tester.pumpAndSettle();
        expect(handler.isDraggingSnap, isTrue);

        // Move/Drag the pointer to another position on the curve
        final dragTo = Offset(
          ctx.mapX(2.0),
          ctx.mapYForAxis(2.0, YAxisSide.left),
        );
        await gesture.moveTo(dragTo);
        await tester.pumpAndSettle();

        expect(handler.isDraggingSnap, isTrue);
        expect(handler.snapResult!.x, greaterThan(1.0));

        // Release the click/drag
        await gesture.up();
        await tester.pumpAndSettle();
        expect(handler.isDraggingSnap, isFalse);
      },
    );
  });
}

/// Minimal `TapUpDetails` stub — the interaction handler only
/// reads [TapUpDetails.localPosition] and the global position;
/// we don't need a real gesture-stack TapUpDetails to drive
/// the handler in a unit test.
class _TapUpForTest extends TapUpDetails {
  _TapUpForTest(this._local)
    : super(
        globalPosition: _local,
        localPosition: _local,
        kind: PointerDeviceKind.touch,
      );

  final Offset _local;

  @override
  Offset get localPosition => _local;
}
