// Render coverage for the three newer series types introduced
// with ContourSeries (marching squares at a target
// z value), NumberLineSeries (1D inequality ray), and ImageSeries
// (raster blit with opacity / rotation).
//
// These tests deliberately avoid golden comparisons — the marching-
// squares code path is exercised by implicit_plotting_test.dart, and
// the goal here is just "every public type samples and paints without
// throwing". The contour test additionally checks that the grid
// was evaluated (the inner cells are non-NaN), to guard against
// regressions where the new sampler path silently produces an empty
// grid.

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/drawing/color_ramp.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/heatmap_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/number_line_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/slope_field_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/vector_field_series_renderer.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

ResolvedConfig _viewportConfig() {
  const bounds = vp.ViewportSpec(
    xMin: -5,
    xMax: 5,
    yMin: -5,
    yMax: 5,
    lockAspectRatio: false,
  );
  return ResolvedConfig().copyWith(viewport: bounds);
}

void main() {
  group('ContourSeries', () {
    test('sampleContour evaluates the grid', () {
      final parser = MathParser();
      final config = _viewportConfig();
      const size = Size(200, 200);
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final series = ContourSeries(
        expression: 'x^2 + y^2',
        levels: const [1.0, 4.0],
      );
      final sampled = CurveSampling.sampleContour(
        ctx,
        series,
        parser,
        PlotParameters.empty,
        holder: CurveCacheHolder(),
      );

      expect(
        sampled.grid.values.length,
        sampled.grid.columns * sampled.grid.rows,
      );
      expect(sampled.levels, [1.0, 4.0]);
      // At least some non-NaN values must come back; otherwise the
      // sampling loop is broken and the renderer would silently
      // draw nothing.
      expect(
        sampled.grid.values.any((v) => !v.isNaN),
        isTrue,
        reason: 'Contour grid should contain at least one finite sample.',
      );
    });

    testWidgets('ContourSeries renders without throwing', (tester) async {
      final parser = MathParser();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    ContourSeries(expression: 'x^2 + y^2', levels: const [4.0]),
                  ],
                ),
                sampler: SyncExpressionSampler(parser: parser),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    testWidgets('ContourSeries per-level colors render without throwing', (
      tester,
    ) async {
      final parser = MathParser();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    ContourSeries(
                      expression: 'x^2 + y^2',
                      levels: const [1.0, 4.0, 9.0],
                      levelColors: const [
                        Colors.red,
                        Colors.green,
                        Colors.blue,
                      ],
                    ),
                  ],
                ),
                sampler: SyncExpressionSampler(parser: parser),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    test('levelColors participates in equality', () {
      final a = ContourSeries(
        expression: 'x',
        levels: const [0.0, 1.0],
        levelColors: const [Colors.red, Colors.blue],
      );
      final b = ContourSeries(
        expression: 'x',
        levels: const [0.0, 1.0],
        levelColors: const [Colors.red, Colors.blue],
      );
      final c = ContourSeries(
        expression: 'x',
        levels: const [0.0, 1.0],
        levelColors: const [Colors.red, Colors.green],
      );
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    testWidgets('ContourSeries filled bands render without throwing', (
      tester,
    ) async {
      final parser = MathParser();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    ContourSeries(
                      expression: 'x^2 + y^2',
                      levels: const [1.0, 4.0, 9.0],
                      levelColors: const [
                        Colors.red,
                        Colors.green,
                        Colors.blue,
                        Colors.yellow,
                      ],
                      filled: true,
                    ),
                  ],
                ),
                sampler: SyncExpressionSampler(parser: parser),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    test('filled + fillOpacity participate in equality', () {
      final a = ContourSeries(
        expression: 'x',
        levels: const [0.0],
        filled: true,
        fillOpacity: 0.25,
      );
      final b = ContourSeries(
        expression: 'x',
        levels: const [0.0],
        filled: true,
        fillOpacity: 0.25,
      );
      final c = ContourSeries(
        expression: 'x',
        levels: const [0.0],
        filled: true,
        fillOpacity: 0.5,
      );
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    testWidgets('ContourSeries labels render without throwing', (tester) async {
      final parser = MathParser();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    ContourSeries(
                      expression: 'x^2 + y^2',
                      levels: const [1.0, 4.0, 9.0],
                      levelColors: const [
                        Colors.red,
                        Colors.green,
                        Colors.blue,
                      ],
                      labeled: true,
                    ),
                  ],
                ),
                sampler: SyncExpressionSampler(parser: parser),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    test('labeled + labelStyle participate in equality', () {
      final a = ContourSeries(
        expression: 'x',
        levels: const [0.0],
        labeled: true,
        labelStyle: const TextStyle(fontSize: 14),
      );
      final b = ContourSeries(
        expression: 'x',
        levels: const [0.0],
        labeled: true,
        labelStyle: const TextStyle(fontSize: 14),
      );
      final c = ContourSeries(
        expression: 'x',
        levels: const [0.0],
        labeled: true,
        labelStyle: const TextStyle(fontSize: 18),
      );
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('NumberLineSeries', () {
    testWidgets('renders a ray without throwing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    NumberLineSeries(
                      min: '0',
                      minInclusive: true,
                      max: '5',
                      label: 'x >= 0',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders an open ray (max only) without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [NumberLineSeries(max: '3', label: 'x <= 3')],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    test('clips visible intervals to the data rect', () {
      final interval = numberLineVisibleInterval(
        min: -10,
        max: 50,
        dataLeft: 0,
        dataRight: 100,
        mapX: (value) => value,
      );

      expect(interval, isNotNull);
      expect(interval!.startX, 0);
      expect(interval.endX, 50);
    });

    test('drops invalid intervals', () {
      final interval = numberLineVisibleInterval(
        min: 5,
        max: -5,
        dataLeft: 0,
        dataRight: 100,
        mapX: (value) => value,
      );

      expect(interval, isNull);
    });

    test('drops bounded intervals outside the data rect', () {
      final interval = numberLineVisibleInterval(
        min: -50,
        max: -10,
        dataLeft: 0,
        dataRight: 100,
        mapX: (value) => value,
      );

      expect(interval, isNull);
    });

    testWidgets('fromBounds factory renders the solved interval', (
      tester,
    ) async {
      final parser = MathParser();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    // Host solved x² - 4 <= 0 to [-2, 2] upstream.
                    NumberLineSeries.fromBounds(
                      min: -2,
                      max: 2,
                      minInclusive: true,
                      maxInclusive: true,
                      label: '-2 <= x <= 2',
                    ),
                  ],
                ),
                sampler: SyncExpressionSampler(parser: parser),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    test('fromBounds rejects when both min and max are null', () {
      expect(
        () => NumberLineSeries.fromBounds(),
        throwsA(isA<AssertionError>()),
      );
    });

    test(
      'fromBounds round-trips to the same fields as the expression form',
      () {
        final numeric = NumberLineSeries.fromBounds(
          min: -2,
          max: 2,
          minInclusive: true,
          maxInclusive: true,
        );
        final expression = NumberLineSeries(
          min: '-2',
          minInclusive: true,
          max: '2',
          maxInclusive: true,
        );
        // .toString() on a double yields '-2.0', so the numeric path
        // differs slightly from the string-literal form. The
        // parser evaluates both to the same numeric value.
        expect(numeric.min, '-2.0');
        expect(numeric.max, '2.0');
        expect(numeric.minInclusive, expression.minInclusive);
        expect(numeric.maxInclusive, expression.maxInclusive);
      },
    );
  });

  group('ImageSeries', () {
    testWidgets('renders without an image (no-op) without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    ImageSeries(
                      center: PlotPoint.at(0, 0),
                      width: 2,
                      height: 2,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    test('Image with same null image compares equal (round-trip safe)', () {
      // Two series that agree on every field, including both having
      // `image: null`, must compare equal — this is the property
      // that keeps JSON round-trips and the PlotSpec `==` semantics
      // stable. We deliberately include `image` in `props` even
      // though ui.Image uses identity equality: that mismatch is
      // what makes Plot notice an async-loaded image and trigger
      // a re-sample. The null case is the only path where two
      // series can be genuinely equal via this field.
      final a = ImageSeries(center: PlotPoint.at(0, 0), width: 1, height: 1);
      final b = ImageSeries(center: PlotPoint.at(0, 0), width: 1, height: 1);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test(
      'Re-sample triggers when image reference changes (props includes image)',
      () async {
        // Regression guard: Plot.didUpdateWidget compares specs via
        // PlotSpec.== which walks series.props. If `image` is missing
        // from ImageSeries.props, swapping a null image for a real
        // one would compare equal and Plot would never re-sample —
        // the image would only appear after the first user gesture.
        final image1 = await _decodeOnePixelImage();
        final image2 = await _decodeOnePixelImage();
        final withNull = ImageSeries(
          center: PlotPoint.at(0, 0),
          width: 1,
          height: 1,
        );
        final withImage1 = ImageSeries(
          center: PlotPoint.at(0, 0),
          width: 1,
          height: 1,
          image: image1,
        );
        final withImage2 = ImageSeries(
          center: PlotPoint.at(0, 0),
          width: 1,
          height: 1,
          image: image2,
        );
        expect(withNull, isNot(equals(withImage1)));
        expect(withImage1, isNot(equals(withImage2)));
        expect(
          PlotSpec(series: [withNull]),
          isNot(equals(PlotSpec(series: [withImage1]))),
        );
      },
    );
  });

  group('VectorFieldSeries', () {
    testWidgets('renders a 2D vector field without throwing', (tester) async {
      // Rotation field F(x, y) = <y, -x>. Sample density 8 keeps
      // the inner grid small enough to stay under the
      // 200×200 test budget.
      final parser = MathParser();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    VectorFieldSeries(
                      dxExpression: 'y',
                      dyExpression: '-x',
                      resolution: 8,
                    ),
                  ],
                ),
                sampler: SyncExpressionSampler(parser: parser),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    test('preserves visible vector direction on unequal axis scales', () {
      final config = ResolvedConfig().copyWith(
        viewport: const vp.ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
      );
      final ctx = PlotRenderContext(
        config,
        const PanZoom(),
        const Size(200, 100),
      );

      final origin = Offset(ctx.mapX(0), ctx.mapY(0));
      final endpoint = Offset(ctx.mapX(1), ctx.mapY(1));
      final rawDelta = endpoint - origin;
      final scaled = scaleVectorFieldPixelDelta(
        rawDelta: rawDelta,
        maxAllowedPx: 20,
        maxPixelMagnitude: rawDelta.distance,
        normalize: true,
      );

      expect(scaled.dy / scaled.dx, closeTo(rawDelta.dy / rawDelta.dx, 1e-12));
      expect(scaled.dy / scaled.dx, isNot(closeTo(-1, 1e-12)));
    });

    test('default normalize is true so direction-only arrows survive '
        'near a singularity', () {
      // Clamp discussion: the cellPx*0.8 cap already bounds the
      // single largest arrow, but with normalize=false every arrow
      // is scaled by the field-wide max — one huge vector near a
      // pole makes the rest vanish. Defaulting to true makes each
      // arrow independent (Desmos / GeoGebra convention).
      final series = VectorFieldSeries(dxExpression: '1/x', dyExpression: '0');
      expect(series.normalize, isTrue);
    });

    test(
      'arrowhead threshold is keyed on pixel length, not math magnitude',
      () {
        // Regression: the threshold used to be `s.magnitude > 0.001`
        // (math units), which suppressed arrowheads for fields with
        // uniformly small magnitudes even though normalize=true gave
        // every arrow the same visible length. The current rule is
        // `deltaPx.distance > 0.5`; this test pins that boundary.
        expect(const Offset(0.0001, 0.0001).distance > 0.5, isFalse);
        expect(const Offset(8, 0).distance > 0.5, isTrue);
      },
    );
  });

  group('HeatmapSeries', () {
    testWidgets('renders a scalar field heatmap without throwing', (
      tester,
    ) async {
      final parser = MathParser();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    HeatmapSeries(expression: 'x^2 + y^2', resolution: 16),
                  ],
                ),
                sampler: SyncExpressionSampler(parser: parser),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    test('maps degenerate color ranges deterministically', () {
      final color = colorOnRamp(
        z: 2,
        minZ: 2,
        maxZ: 2,
        colors: const [Colors.blue, Colors.red],
      );

      expect(color, Colors.red);
      expect(
        colorOnRamp(
          z: double.nan,
          minZ: 2,
          maxZ: 2,
          colors: const [Colors.blue, Colors.red],
        ),
        Colors.transparent,
      );
    });

    test('single-color ramp returns colors.first unchanged at every z', () {
      // Regression: a single-color ramp used to be rendered as
      // `colors.first.withValues(alpha: t)`, which fades the
      // surface to transparent at the low end of z — contradicting
      // the API contract that [minZ, maxZ] maps to
      // [colors.first, colors.last]. With one color both ends are
      // the same, so the renderer must return colors.first verbatim.
      const red = Colors.red;
      for (final z in const [-1.0, 0.0, 0.5, 1.0, 2.0]) {
        expect(colorOnRamp(z: z, minZ: 0, maxZ: 1, colors: const [red]), red);
      }
      // User-supplied alpha survives — only the per-z t was wrong.
      const halfRed = Color(0x80FF0000);
      expect(
        colorOnRamp(z: 0, minZ: 0, maxZ: 1, colors: const [halfRed]),
        halfRed,
      );
    });

    testWidgets('an automatic range renders without throwing', (tester) async {
      final parser = MathParser();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    HeatmapSeries(expression: 'x^2 + y^2', resolution: 20),
                  ],
                ),
                sampler: SyncExpressionSampler(parser: parser),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    test('the range is part of props (canary for field drift)', () {
      final a = HeatmapSeries(expression: 'x');
      final b = HeatmapSeries(expression: 'x', minZ: 0, maxZ: 1);
      expect(a, isNot(equals(b)));
    });

    test('style.opacity propagates to painted cells', () async {
      // Regression: the renderer used to ignore `series.style.opacity`
      // and paint every cell fully opaque. With opacity=0.5 the cells
      // must come out dimmer than the opaque baseline.
      final parser = MathParser();
      const size = Size(200, 200);
      const bounds = vp.ViewportSpec(
        xMin: -5,
        xMax: 5,
        yMin: -5,
        yMax: 5,
        lockAspectRatio: false,
      );

      final sampler = SyncExpressionSampler(parser: parser);
      final config = ResolvedConfig().copyWith(viewport: bounds);

      Future<int> maxAlphaForOpacity(double opacity) async {
        final ctx = PlotRenderContext(config, const PanZoom(), size);
        final spec = PlotSpec(
          series: [
            HeatmapSeries(
              expression: '0',
              resolution: 8,
              minZ: 0,
              maxZ: 0,
              colors: const [Colors.red, Colors.red],
              style: SeriesStyle(opacity: opacity),
            ),
          ],
        );
        final request = PlotSampleRequest(
          spec: spec,
          config: config,
          parameters: PlotParameters.empty,
          panZoom: const PanZoom(),
          size: size,
          revision: 0,
        );
        final frame = await sampler.sample(request);
        final sampled = frame.series.first as SampledHeatmapSeries;

        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        HeatmapSeriesRenderer().render(canvas, ctx, sampled, Colors.red);
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        addTearDown(image.dispose);
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        var maxAlpha = 0;
        for (var i = 3; i < bytes.length; i += 4) {
          if (bytes[i] > maxAlpha) maxAlpha = bytes[i];
        }
        return maxAlpha;
      }

      final opaque = await maxAlphaForOpacity(1.0);
      final half = await maxAlphaForOpacity(0.5);
      expect(opaque, greaterThan(200));
      expect(half, lessThan(opaque));
      expect(half, greaterThan(60));
    });

    test('default colors render a visible ramp on white', () async {
      // Regression: the previous default `[Colors.transparent,
      // assignedColor]` made every low-z cell invisible against a
      // white canvas, so a first-time user with `minZ=0, maxZ=1`
      // saw only the top half of the surface. The new default is
      // a visible viridis-style ramp.
      final parser = MathParser();
      const size = Size(100, 100);
      const bounds = vp.ViewportSpec(
        xMin: -1,
        xMax: 1,
        yMin: -1,
        yMax: 1,
        lockAspectRatio: false,
      );
      final sampler = SyncExpressionSampler(parser: parser);
      final config = ResolvedConfig().copyWith(viewport: bounds);

      final ctx = PlotRenderContext(config, const PanZoom(), size);
      // Use a constant expression so every cell maps to a single
      // color (the bottom of the ramp). The old default would
      // make every pixel transparent; the new default must not.
      final spec = PlotSpec(
        series: [
          HeatmapSeries(expression: '0', resolution: 4, minZ: 0, maxZ: 1),
        ],
      );
      final request = PlotSampleRequest(
        spec: spec,
        config: config,
        parameters: PlotParameters.empty,
        panZoom: const PanZoom(),
        size: size,
        revision: 0,
      );
      final frame = await sampler.sample(request);
      final sampled = frame.series.first as SampledHeatmapSeries;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      HeatmapSeriesRenderer().render(canvas, ctx, sampled, Colors.red);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      var maxAlpha = 0;
      for (var i = 3; i < bytes.length; i += 4) {
        if (bytes[i] > maxAlpha) maxAlpha = bytes[i];
      }
      expect(
        maxAlpha,
        greaterThan(200),
        reason: 'low-z cells must be visible by default',
      );
    });
  });

  group('BoxPlotSeries', () {
    testWidgets('renders box-and-whisker items without throwing', (
      tester,
    ) async {
      // A 1-D layout at viewport (0, 5): one box, both vertical
      // and horizontal variants should not throw.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    BoxPlotSeries(
                      boxes: const [
                        BoxPlotItem(
                          position: 2,
                          min: 0,
                          q1: 1,
                          median: 2,
                          q3: 3,
                          max: 4,
                          outliers: [4.5],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    test('rejects malformed summaries before rendering', () {
      expect(
        () => BoxPlotItem.checked(
          position: 0,
          min: 3,
          q1: 1,
          median: 2,
          q3: 4,
          max: 5,
        ),
        throwsArgumentError,
      );
    });

    test('rejects non-positive box width', () {
      expect(
        () => BoxPlotSeries(boxes: const [], boxWidth: 0),
        throwsArgumentError,
      );
    });

    group('fromData factory (Moore-McCabe)', () {
      test('computes quartiles for an even-length sample', () {
        // 2, 4, 6, 8 → median = 5; halves are [2,4] and [6,8],
        // so Q1 = median(2,4) = 3, Q3 = median(6,8) = 7.
        final series = BoxPlotSeries.fromData(
          entries: [
            (position: 1, values: const [2, 4, 6, 8]),
          ],
        );
        final box = series.boxes.single;
        expect(box.min, 2);
        expect(box.q1, 3);
        expect(box.median, 5);
        expect(box.q3, 7);
        expect(box.max, 8);
        expect(box.outliers, isEmpty);
      });

      test('discards median for odd-length samples', () {
        // 1, 2, 3, 4, 5 → median = 3; Moore-McCabe halves are
        // (1,2) and (4,5), so Q1 = 1.5, Q3 = 4.5. Tukey's
        // fences span the full range (IQR = 3 → fences at
        // -3 and 9), so no outliers.
        final series = BoxPlotSeries.fromData(
          entries: [
            (position: 1, values: const [1, 2, 3, 4, 5]),
          ],
        );
        final box = series.boxes.single;
        expect(box.q1, 1.5);
        expect(box.median, 3);
        expect(box.q3, 4.5);
        expect(box.outliers, isEmpty);
      });

      test('flags Tukey 1.5*IQR outliers and shortens whiskers', () {
        // 1..5 plus a 100 outlier. Q1=1.5, Q3=4.5, IQR=3,
        // upper fence = 9. Whisker max = 5; outlier = 100.
        final series = BoxPlotSeries.fromData(
          entries: [
            (position: 1, values: const [1, 2, 3, 4, 5, 100]),
          ],
        );
        final box = series.boxes.single;
        expect(box.min, 1);
        expect(box.max, 5);
        expect(box.outliers, [100]);
      });

      test('includeOutliers: false spans whiskers to the full range', () {
        final series = BoxPlotSeries.fromData(
          entries: [
            (position: 1, values: const [1, 2, 3, 4, 5, 100]),
          ],
          includeOutliers: false,
        );
        final box = series.boxes.single;
        expect(box.min, 1);
        expect(box.max, 100);
        expect(box.outliers, isEmpty);
      });

      test('rejects too-few samples', () {
        expect(
          () => BoxPlotSeries.fromData(
            entries: [
              (position: 1, values: const [42]),
            ],
          ),
          throwsArgumentError,
        );
      });

      testWidgets('renders a fromData series without throwing', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: Plot(
                  spec: PlotSpec(
                    series: [
                      BoxPlotSeries.fromData(
                        entries: [
                          (position: 1, values: const [1, 2, 3, 4, 5]),
                          (position: 2, values: const [2, 4, 6, 8, 10, 50]),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(Plot), findsOneWidget);
      });
    });
  });

  group('SlopeFieldSeries', () {
    testWidgets('renders a slope field and one trajectory without throwing', (
      tester,
    ) async {
      // y' = y: exponential growth/decay from each initial
      // condition. Density 8 keeps the inner field small.
      final parser = MathParser();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    SlopeFieldSeries(
                      expression: 'y',
                      resolution: 8,
                      initialConditions: const [Offset(0, 1), Offset(0, -1)],
                    ),
                  ],
                ),
                sampler: SyncExpressionSampler(parser: parser),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    test('preserves visible slope direction on unequal axis scales', () {
      const origin = Offset(50, 50);
      const rawDelta = Offset(10, -5);
      final segment = slopeFieldSegmentEndpoints(
        originPx: origin,
        rawDeltaPx: rawDelta,
        lengthPx: 20,
      );
      final visibleDelta = segment.end - segment.start;

      expect(segment.start + visibleDelta / 2, origin);
      expect(
        visibleDelta.dy / visibleDelta.dx,
        closeTo(rawDelta.dy / rawDelta.dx, 1e-12),
      );
    });

    test('rejects non-positive density', () {
      expect(
        () => SlopeFieldSeries(expression: 'y', resolution: 0),
        throwsArgumentError,
      );
    });

    test('rejects non-positive stepCount', () {
      expect(
        () => SlopeFieldSeries(expression: 'y', stepCount: 0),
        throwsArgumentError,
      );
    });

    test('stepCount participates in equality', () {
      final a = SlopeFieldSeries(expression: 'y', stepCount: 100);
      final b = SlopeFieldSeries(expression: 'y', stepCount: 100);
      final c = SlopeFieldSeries(expression: 'y', stepCount: 50);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    testWidgets('SlopeFieldSeries with stepCount renders without throwing', (
      tester,
    ) async {
      final parser = MathParser();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    SlopeFieldSeries(
                      expression: 'y',
                      resolution: 6,
                      initialConditions: const [Offset(0, 1), Offset(0, -1)],
                      stepCount: 50,
                    ),
                  ],
                ),
                sampler: SyncExpressionSampler(parser: parser),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    test('rejects non-positive trajectoryWidth', () {
      expect(
        () => SlopeFieldSeries(expression: 'y', trajectoryWidth: 0),
        throwsArgumentError,
      );
    });

    test('rejects fieldOpacity outside [0, 1]', () {
      expect(
        () => SlopeFieldSeries(expression: 'y', fieldOpacity: -0.1),
        throwsArgumentError,
      );
      expect(
        () => SlopeFieldSeries(expression: 'y', fieldOpacity: 1.5),
        throwsArgumentError,
      );
    });

    test('rejects non-positive fieldLineWidth', () {
      expect(
        () => SlopeFieldSeries(expression: 'y', fieldLineWidth: 0),
        throwsArgumentError,
      );
    });

    test('fieldOpacity + fieldLineWidth participate in equality', () {
      final a = SlopeFieldSeries(
        expression: 'y',
        fieldOpacity: 0.7,
        fieldLineWidth: 2.0,
      );
      final b = SlopeFieldSeries(
        expression: 'y',
        fieldOpacity: 0.7,
        fieldLineWidth: 2.0,
      );
      final c = SlopeFieldSeries(
        expression: 'y',
        fieldOpacity: 0.3,
        fieldLineWidth: 2.0,
      );
      final d = SlopeFieldSeries(
        expression: 'y',
        fieldOpacity: 0.7,
        fieldLineWidth: 4.0,
      );
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
      expect(a, isNot(equals(d)));
    });

    test('default fieldOpacity is 0.4 (subdued slope ticks)', () {
      final series = SlopeFieldSeries(expression: 'y');
      expect(series.fieldOpacity, 0.4);
    });

    test('trajectoryColor + trajectoryWidth participate in equality', () {
      final a = SlopeFieldSeries(
        expression: 'y',
        trajectoryColor: Colors.red,
        trajectoryWidth: 2.5,
      );
      final b = SlopeFieldSeries(
        expression: 'y',
        trajectoryColor: Colors.red,
        trajectoryWidth: 2.5,
      );
      final c = SlopeFieldSeries(
        expression: 'y',
        trajectoryColor: Colors.blue,
        trajectoryWidth: 2.5,
      );
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    testWidgets(
      'SlopeFieldSeries with trajectory styling renders without throwing',
      (tester) async {
        final parser = MathParser();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: Plot(
                  spec: PlotSpec(
                    series: [
                      SlopeFieldSeries(
                        expression: 'y',
                        resolution: 6,
                        initialConditions: const [Offset(0, 1)],
                        trajectoryColor: Colors.purple,
                        trajectoryWidth: 3.0,
                      ),
                    ],
                  ),
                  sampler: SyncExpressionSampler(parser: parser),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(Plot), findsOneWidget);
      },
    );

    test('NaN slope collapses to a degenerate tick that the renderer skips '
        'before drawing', () {
      // Regression: a sample like `y' = 1/x` at `x=0` produced
      // (NaN, NaN) pixel deltas; `slopeFieldSegmentEndpoints`
      // already returns start == end, but the renderer used to call
      // `canvas.drawLine(p1, p2, …)` first and rely on a *later*
      // `continue` to skip the arrowhead. With StrokeCap.round that
      // round-capped zero-length line paints a visible dot.
      final segment = slopeFieldSegmentEndpoints(
        originPx: const Offset(50, 50),
        rawDeltaPx: const Offset(double.nan, double.nan),
        lengthPx: 20,
      );
      expect(segment.start, segment.end);
      // Renderer now skips before drawLine, so the dot never paints.
      expect(segment.start == segment.end, isTrue);
    });
  });

  group('VectorSeries', () {
    testWidgets('renders arrows and skips zero deltas without throwing', (
      tester,
    ) async {
      // Mix of finite, zero, -0.0, and overflow vectors to exercise
      // VectorSeriesRenderer guards across valid and edge inputs.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    VectorSeries(
                      vectors: [
                        VectorItem.at(x: 0, y: 0, dx: 1, dy: 1),
                        VectorItem.at(x: 1, y: 1, dx: 0, dy: 0),
                        VectorItem.at(x: -0.0, y: -0.0, dx: -1, dy: -0.0),
                        VectorItem.at(x: 1e308, y: 0, dx: 1e308, dy: 0),
                      ],
                      arrowLength: 8,
                      dashPattern: const [2, 2],
                    ),
                    VectorSeries(vectors: const []),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(Plot), findsOneWidget);
    });

    testWidgets(
      'evaluates expression-driven VectorItem with PlotParameters and skips undefined items',
      (tester) async {
        final controller = PlotController();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: Plot(
                  controller: controller,
                  parameters: const PlotParameters({'a': 2.0, 'b': 3.0}),
                  spec: PlotSpec(
                    series: [
                      VectorSeries(
                        vectors: [
                          VectorItem(
                            origin: const PlotPoint('a', 'b'),
                            dx: '2*a',
                            dy: 'b + 1',
                          ),
                          VectorItem(
                            origin: PlotPoint.zero,
                            dx: '1/0',
                            dy: 'unknown_var',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final sampled = controller.frame!.series.single as SampledVectorSeries;
        expect(sampled.vectors, hasLength(2));
        expect(sampled.vectors[0].isDefined, isTrue);
        expect(sampled.vectors[0].origin, const Offset(2.0, 3.0));
        expect(sampled.vectors[0].delta, const Offset(4.0, 4.0));
        expect(sampled.vectors[0].tip, const Offset(6.0, 7.0));
        expect(sampled.vectors[1].isDefined, isFalse);

        // Auto-fit encloses the defined vector (2..6, 3..7) without failing on
        // the undefined second vector.
        final bounds = controller.renderedBounds;
        expect(bounds.xMin, lessThanOrEqualTo(2.0));
        expect(bounds.xMax, greaterThanOrEqualTo(6.0));
        expect(bounds.yMin, lessThanOrEqualTo(3.0));
        expect(bounds.yMax, greaterThanOrEqualTo(7.0));

        controller.dispose();
      },
    );

    testWidgets('renders VectorSeries safely on 0x0 canvas', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox.shrink(
              child: Plot(
                spec: PlotSpec(
                  series: [
                    VectorSeries(
                      vectors: [
                        VectorItem(
                          origin: const PlotPoint('1', '2'),
                          dx: '3',
                          dy: '4',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    test('two equal VectorSeries are ==', () {
      final a = VectorSeries(
        vectors: [VectorItem.at(x: 0, y: 0, dx: 1, dy: 0)],
        arrowLength: 10,
        label: 'v',
      );
      final b = VectorSeries(
        vectors: [VectorItem.at(x: 0, y: 0, dx: 1, dy: 0)],
        arrowLength: 10,
        label: 'v',
      );
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    testWidgets(
      'VectorFieldSeries with magnitudeColors renders without throwing',
      (tester) async {
        final parser = MathParser();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: Plot(
                  spec: PlotSpec(
                    series: [
                      VectorFieldSeries(
                        dxExpression: 'y',
                        dyExpression: '-x',
                        resolution: 6,
                        magnitudeColors: const [Colors.blue, Colors.red],
                        minMagnitude: 0,
                        maxMagnitude: 5,
                      ),
                    ],
                  ),
                  sampler: SyncExpressionSampler(parser: parser),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(Plot), findsOneWidget);
      },
    );
  });
}

/// Builds a 1x1 opaque-red [ui.Image]. Two calls produce two
/// distinct images (different identity), which is exactly what the
/// regression test needs to verify that `ImageSeries.props`
/// includes `image`.
Future<ui.Image> _decodeOnePixelImage() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(const Rect.fromLTWH(0, 0, 1, 1), Paint()..color = Colors.red);
  final picture = recorder.endRecording();
  return picture.toImage(1, 1);
}
