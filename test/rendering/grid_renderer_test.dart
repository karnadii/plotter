// Extended grid types and line styles.
//
// Covers:
//   * `GridStyle.dots()` + `GridStyle.isometric()` factory defaults
//   * `GridType.dots` renders filled circles at grid intersections
//     (visible by sampling an intersection pixel)
//   * `GridType.isometric` renders lines (visible by sampling on a
//     non-orthogonal angle — a cartesian grid would leave the
//     sample pixel blank)
//   * `PlotLineStyle` patterns round-trip via the
//     `PlotLineStylePattern.dashPattern` extension
//   * Dashed / dotted line styles change the number of "ink" pixels
//     vs. solid (smoke test — solid > dashed > dotted on a long
//     horizontal line)

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/grid/grid_renderer.dart';
import 'package:plotter/src/rendering/axes/label_renderer.dart';
import 'package:plotter/src/rendering/drawing/path_utils.dart';
import 'package:plotter/src/core/constants.dart';

const _legacyTestEngine = PlotChromeConfig(
  opacity: OpacityLayers.opaque,
  targetPixelGap: 120,
  smallCanvasGap: 120,
);

void main() {
  group('PlotLineStyle extension', () {
    test('solid returns null dashPattern (no work in the hot path)', () {
      expect(PlotLineStyle.solid.dashPattern, isNull);
    });

    test('non-solid patterns are non-empty positive doubles', () {
      for (final style in PlotLineStyle.values) {
        if (style == PlotLineStyle.solid) continue;
        final pattern = style.dashPattern;
        expect(pattern, isNotNull, reason: '$style should have a pattern');
        expect(pattern, isNotEmpty);
        for (final p in pattern!) {
          expect(p, greaterThan(0), reason: '$style pattern has non-positive');
        }
      }
    });
  });

  group('PlotGrid factories & defaults', () {
    test('DotGrid defaults dotRadius to 1.5', () {
      const c = DotGrid();
      expect(c.dotRadius, 1.5);
    });

    test('DotGrid honours dotRadius override', () {
      const c = DotGrid(dotRadius: 3.5);
      expect(c.dotRadius, 3.5);
    });

    test('IsometricGrid defaults spacing to null (auto) and angle to pi/6', () {
      const c = IsometricGrid();
      // null = derive from xGridSpacing at render time.
      expect(c.spacing, isNull);
      expect(c.angle, closeTo(math.pi / 6, 1e-12));
    });

    test('IsometricGrid honours spacing and angle overrides', () {
      const c = IsometricGrid(spacing: 0.5, angle: 0.0);
      expect(c.spacing, 0.5);
      expect(c.angle, 0.0);
      expect(c.copyWith(angle: math.pi / 4).angle, closeTo(math.pi / 4, 1e-12));
      expect(c, isNot(equals(const IsometricGrid(spacing: 0.5))));
    });
  });

  group('GridRenderer pixels', () {
    Future<Uint8List> renderGrid(
      PlotGrid grid,
      Size size, {
      Color background = const Color(0xFFFFFFFF),
      PanZoom viewportPosition = const PanZoom(),
    }) async {
      final config = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: true,
        ),
        grid: grid,
      );
      final ctx = PlotRenderContext(config, viewportPosition, size);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(Offset.zero & size, Paint()..color = background);
      GridRenderer.drawGrid(canvas, ctx);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      return data!.buffer.asUint8List();
    }

    int countDarkPixels(Uint8List bytes, Size size) {
      // Counts pixels where the R channel < 128 (the grid color is
      // a near-black grey so it shows up as "dark"). Used as a
      // rough ink-density signal for the line-style smoke test.
      var count = 0;
      for (var i = 0; i < bytes.length; i += 4) {
        if (bytes[i] < 128) count++;
      }
      return count;
    }

    test('dots grid marks intersection pixels', () async {
      final size = const Size(400, 400);
      final bytes = await renderGrid(
        const DotGrid(color: Color(0xFF000000), dotRadius: 2),
        size,
      );
      // The intersection of a major gridline with the row y=0
      // sits on the horizontal middle of the canvas. With
      // dot radius 2, the surrounding 4x4 block should contain
      // at least one "dark" pixel.
      final cx = (size.width / 2).round();
      final cy = (size.height / 2).round();
      var hasDark = false;
      for (var dy = -2; dy <= 2 && !hasDark; dy++) {
        for (var dx = -2; dx <= 2 && !hasDark; dx++) {
          final off = ((cy + dy) * size.width.toInt() + (cx + dx)) * 4;
          if (bytes[off] < 128) hasDark = true;
        }
      }
      expect(hasDark, isTrue, reason: 'dots grid should mark the center');
    });

    test(
      'isometric grid defaults to 30/90/150 deg and supports custom angle',
      () async {
        final size = const Size(400, 400);
        final defaultBytes = await renderGrid(
          const IsometricGrid(color: Color(0xFF000000), lineWidth: 1.5),
          size,
        );
        final horizontalBytes = await renderGrid(
          const IsometricGrid(
            color: Color(0xFF000000),
            lineWidth: 1.5,
            angle: 0,
          ),
          size,
        );

        final cx = size.width / 2;
        final cy = size.height / 2;

        int countAlongRay(Uint8List bytes, double cosA, double sinA) {
          var hits = 0;
          for (var t = 10; t < 80; t += 5) {
            final px = (cx + t * cosA).round();
            final py = (cy - t * sinA).round();
            if (px < 0 ||
                py < 0 ||
                px >= size.width.toInt() ||
                py >= size.height.toInt()) {
              continue;
            }
            final off = (py * size.width.toInt() + px) * 4;
            if (bytes[off] < 128) hits++;
          }
          return hits;
        }

        // Default (pi/6 = 30 deg): draws 30 deg diagonal and 90 deg vertical.
        expect(
          countAlongRay(defaultBytes, 0.8660254, 0.5),
          greaterThan(2),
          reason: 'default isometric grid should draw along 30° rays',
        );
        expect(
          countAlongRay(defaultBytes, 0.0, 1.0),
          greaterThan(2),
          reason: 'default isometric grid should draw 90° vertical lines',
        );

        // angle: 0 draws 0 deg horizontal and 60 deg diagonal.
        expect(
          countAlongRay(horizontalBytes, 1.0, 0.0),
          greaterThan(2),
          reason: 'IsometricGrid(angle: 0) should draw 0° horizontal lines',
        );
        expect(
          countAlongRay(horizontalBytes, 0.5, 0.8660254),
          greaterThan(2),
          reason: 'IsometricGrid(angle: 0) should draw along 60° rays',
        );
      },
    );

    test(
      'isometric lines cover viewport when panned far from origin',
      () async {
        const size = Size(400, 400);
        final config = ResolvedConfig(
          chromeConfig: _legacyTestEngine,
          viewport: const ViewportSpec(
            xMin: 100,
            xMax: 110,
            yMin: -20,
            yMax: -10,
          ),
          grid: const IsometricGrid(
            color: Color(0xFF000000),
            lineWidth: 1.5,
            showMinor: false,
          ),
        );
        final ctx = PlotRenderContext(config, const PanZoom(), size);
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        GridRenderer.drawGrid(canvas, ctx);
        final image = await recorder.endRecording().toImage(400, 400);
        addTearDown(image.dispose);
        final data = await image.toByteData(format: ImageByteFormat.rawRgba);
        final bytes = data!.buffer.asUint8List();

        var ink = 0;
        for (var i = 0; i < bytes.length; i += 4) {
          if (bytes[i] < 200) ink++;
        }
        expect(
          ink,
          greaterThan(500),
          reason: 'isometric grid must cover a viewport far from origin',
        );
      },
    );

    test(
      'isometric dashed style renders ink and scales spacing with zoom',
      () async {
        const size = Size(400, 400);
        final dashed = await renderGrid(
          const IsometricGrid(
            color: Color(0xFF000000),
            lineWidth: 1.5,
            lineStyle: PlotLineStyle.dashed,
            showMinor: false,
          ),
          size,
        );
        expect(
          countDarkPixels(dashed, size),
          greaterThan(0),
          reason: 'dashed isometric lines must still paint',
        );

        // With auto spacing (spacing == null) the grid pixel
        // density must track zoom like cartesian/polar — spacing is derived
        // from ctx.xGridSpacing which shrinks as the world range shrinks.
        double pixelGapAt(double zoom) {
          final config = ResolvedConfig(
            chromeConfig: _legacyTestEngine,
            viewport: const ViewportSpec(
              xMin: -10,
              xMax: 10,
              yMin: -10,
              yMax: 10,
            ),
            grid: const IsometricGrid(),
          );
          final ctx = PlotRenderContext(config, PanZoom(zoom: zoom), size);
          return ctx.xGridSpacing * (ctx.mapX(1) - ctx.mapX(0)).abs();
        }

        final gap1 = pixelGapAt(1);
        final gap4 = pixelGapAt(4);
        expect(
          gap4,
          lessThanOrEqualTo(gap1 * 1.2),
          reason: 'auto isometric spacing must rescale with zoom',
        );
      },
    );

    test('isometric grid stays anchored while panned and zoomed', () async {
      final size = const Size(400, 400);
      const viewportPosition = PanZoom(zoom: 2, panX: 0.37, panY: -0.29);

      bool hasInkNear(
        Uint8List bytes,
        PlotRenderContext ctx,
        double worldX,
        double worldY,
      ) {
        final px = ctx.mapX(worldX).round();
        final py = ctx.mapY(worldY).round();
        for (var dy = -2; dy <= 2; dy++) {
          for (var dx = -2; dx <= 2; dx++) {
            final sx = px + dx;
            final sy = py + dy;
            if (sx < 0 ||
                sy < 0 ||
                sx >= size.width.toInt() ||
                sy >= size.height.toInt()) {
              continue;
            }
            final off = (sy * size.width.toInt() + sx) * 4;
            if (bytes[off] < 128) return true;
          }
        }
        return false;
      }

      // Default upright (30/90/150 deg): vertical family has line x = 1.0.
      final uprightConfig = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: true,
        ),
        grid: const IsometricGrid(
          showMinor: false,
          color: Color(0xFF000000),
          lineWidth: 1.5,
          spacing: 1,
        ),
      );
      final uprightCtx = PlotRenderContext(
        uprightConfig,
        viewportPosition,
        size,
      );
      final uprightBytes = await renderGrid(
        uprightConfig.grid,
        size,
        viewportPosition: viewportPosition,
      );
      expect(
        hasInkNear(uprightBytes, uprightCtx, 1.0, 0.13),
        isTrue,
        reason:
            'upright isometric vertical major lines should stay on '
            'world-space spacing multiples after pan/zoom',
      );

      // angle: 0 (0/60/120 deg): horizontal family has line y = 1.0.
      final flatConfig = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: true,
        ),
        grid: const IsometricGrid(
          showMinor: false,
          color: Color(0xFF000000),
          lineWidth: 1.5,
          spacing: 1,
          angle: 0,
        ),
      );
      final flatCtx = PlotRenderContext(flatConfig, viewportPosition, size);
      final flatBytes = await renderGrid(
        flatConfig.grid,
        size,
        viewportPosition: viewportPosition,
      );
      expect(
        hasInkNear(flatBytes, flatCtx, 0.13, 1.0),
        isTrue,
        reason:
            'horizontal isometric major lines should stay on '
            'world-space spacing multiples after pan/zoom',
      );
    });

    test('dashed line style reduces ink vs. solid', () async {
      final size = const Size(400, 300);
      final solidBytes = await renderGrid(
        const CartesianGrid(color: Color(0xFF000000), lineWidth: 1),
        size,
      );
      final dashedBytes = await renderGrid(
        const CartesianGrid(
          color: Color(0xFF000000),
          lineWidth: 1,
          lineStyle: PlotLineStyle.dashed,
        ),
        size,
      );
      final solidCount = countDarkPixels(solidBytes, size);
      final dashedCount = countDarkPixels(dashedBytes, size);
      expect(
        dashedCount,
        lessThan(solidCount),
        reason:
            'dashed grid should have less ink than solid '
            '($dashedCount < $solidCount)',
      );
    });

    test('cartesian sub-minor grid adds visible intermediate lines', () async {
      final size = const Size(400, 400);
      final minorOnly = await renderGrid(
        const CartesianGrid(
          minorSubdivisions: 4,
          color: Color(0xFFFFFFFF),
          minorColor: Color(0xFFFFFFFF),
          minorLineWidth: 1,
          showSubMinor: false,
          subMinorColor: Color(0xFF000000),
          subMinorLineWidth: 1,
        ),
        size,
      );
      final withSubMinor = await renderGrid(
        const CartesianGrid(
          minorSubdivisions: 4,
          color: Color(0xFFFFFFFF),
          minorColor: Color(0xFFFFFFFF),
          minorLineWidth: 1,
          showSubMinor: true,
          subMinorColor: Color(0xFF000000),
          subMinorLineWidth: 1,
        ),
        size,
      );

      expect(countDarkPixels(minorOnly, size), equals(0));
      expect(
        countDarkPixels(withSubMinor, size),
        greaterThan(0),
        reason: 'sub-minor grid should add visible ink between minor lines',
      );
    });

    test(
      'polar sub-minor grid adds visible rings between minor rings',
      () async {
        final size = const Size(400, 400);
        final minorOnly = await renderGrid(
          const PolarGrid(
            concentricSubdivisions: 4,
            color: Color(0xFFFFFFFF),
            minorColor: Color(0xFFFFFFFF),
            minorLineWidth: 1,
            showSubMinor: false,
            subMinorColor: Color(0xFF000000),
            subMinorLineWidth: 1,
            showMinorRadial: false,
            showRadiusLabels: false,
          ),
          size,
        );
        final withSubMinor = await renderGrid(
          const PolarGrid(
            concentricSubdivisions: 4,
            color: Color(0xFFFFFFFF),
            minorColor: Color(0xFFFFFFFF),
            minorLineWidth: 1,
            showSubMinor: true,
            subMinorColor: Color(0xFF000000),
            subMinorLineWidth: 1,
            showMinorRadial: false,
            showRadiusLabels: false,
          ),
          size,
        );

        expect(countDarkPixels(minorOnly, size), equals(0));
        expect(
          countDarkPixels(withSubMinor, size),
          greaterThan(0),
          reason: 'polar sub-minor grid should add rings between minor rings',
        );
      },
    );

    test('sub-minor checks compare pixels, not subdivision counts', () async {
      const size = Size(400, 400);
      final cartesianWithout = await renderGrid(
        const CartesianGrid(
          minorSubdivisions: 4,
          color: Color(0xFFFFFFFF),
          minorColor: Color(0xFFFFFFFF),
          showSubMinor: false,
        ),
        size,
      );
      final cartesianWith = await renderGrid(
        const CartesianGrid(
          minorSubdivisions: 4,
          color: Color(0xFFFFFFFF),
          minorColor: Color(0xFFFFFFFF),
          showSubMinor: true,
          subMinorColor: Color(0xFF000000),
          subMinorLineWidth: 1,
        ),
        size,
      );
      expect(
        countDarkPixels(cartesianWith, size),
        greaterThan(countDarkPixels(cartesianWithout, size)),
        reason: 'sub-minor lines a few pixels apart are drawn',
      );

      final polarWithout = await renderGrid(
        const PolarGrid(
          minorSubdivisions: 4,
          color: Color(0xFFFFFFFF),
          minorColor: Color(0xFFFFFFFF),
          showSubMinor: false,
          showMinorRadial: false,
          showRadiusLabels: false,
        ),
        size,
      );
      final polarWith = await renderGrid(
        const PolarGrid(
          minorSubdivisions: 4,
          color: Color(0xFFFFFFFF),
          minorColor: Color(0xFFFFFFFF),
          showSubMinor: true,
          subMinorColor: Color(0xFF000000),
          subMinorLineWidth: 1,
          showMinorRadial: false,
          showRadiusLabels: false,
        ),
        size,
      );
      expect(
        countDarkPixels(polarWith, size),
        greaterThan(countDarkPixels(polarWithout, size)),
        reason: 'polar sub-minor rings must use a pixel threshold',
      );
    });

    test('right log-Y decade labels render with skip tolerance', () async {
      const size = Size(400, 400);
      Future<int> inkFor(bool showRight) async {
        final config = ResolvedConfig(
          chromeConfig: _legacyTestEngine,
          viewport: const ViewportSpec(
            xMin: -5,
            xMax: 5,
            yMin: 0.1,
            yMax: 100,
            lockAspectRatio: true,
          ),
          scale: ScaleSpec.logY,
          rightYAxis: SecondaryAxisSpec(
            yMin: 0.1,
            yMax: 100,
            style: AxisStyle(showTickLabels: showRight),
          ),
          grid: PlotGrid.none,
          theme: PlotTheme.light().copyWith(axisColor: const Color(0xFF000000)),
        );
        final ctx = PlotRenderContext(config, const PanZoom(), size);
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        LabelRenderer.drawLabels(canvas, ctx);
        final image = await recorder.endRecording().toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        addTearDown(image.dispose);
        final data = await image.toByteData(format: ImageByteFormat.rawRgba);
        return countDarkPixels(data!.buffer.asUint8List(), size);
      }

      final hidden = await inkFor(false);
      final shown = await inkFor(true);
      expect(
        shown,
        greaterThan(hidden),
        reason: 'right-axis log decade labels must actually be painted',
      );
    });

    test('polar dashed line style reduces ink vs. solid', () async {
      final size = const Size(400, 400);
      final solidBytes = await renderGrid(
        const PolarGrid(
          color: Color(0xFF000000),
          lineWidth: 1,
          showRadiusLabels: false,
        ),
        size,
      );
      final dashedBytes = await renderGrid(
        const PolarGrid(
          color: Color(0xFF000000),
          lineWidth: 1,
          showRadiusLabels: false,
          lineStyle: PlotLineStyle.dashed,
        ),
        size,
      );
      final solidCount = countDarkPixels(solidBytes, size);
      final dashedCount = countDarkPixels(dashedBytes, size);
      expect(
        dashedCount,
        lessThan(solidCount),
        reason:
            'dashed polar concentric circles + radial lines should have '
            'less ink than solid ($dashedCount < $solidCount)',
      );
    });

    test(
      'polar angle labels use axis color instead of minor grid color',
      () async {
        final size = const Size(800, 800);
        final config = ResolvedConfig(
          chromeConfig: _legacyTestEngine,
          viewport: const ViewportSpec(
            xMin: -10,
            xMax: 10,
            yMin: -10,
            yMax: 10,
            lockAspectRatio: true,
          ),
          grid: const PolarGrid(
            showMinor: true,
            color: Color(0xFFFFFFFF),
            minorColor: Color(0xFFFFFFFF),
            showRadiusLabels: false,
          ),
          theme: PlotTheme.light().copyWith(axisColor: const Color(0xFF000000)),
        );
        final ctx = PlotRenderContext(config, const PanZoom(), size);
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        GridRenderer.drawGrid(canvas, ctx);
        GridRenderer.drawPolarAngleLabels(canvas, ctx);
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        addTearDown(image.dispose);
        final data = await image.toByteData(format: ImageByteFormat.rawRgba);
        final bytes = data!.buffer.asUint8List();

        expect(
          countDarkPixels(bytes, size),
          greaterThan(0),
          reason: 'polar angle labels should render with readable axis color',
        );
      },
    );

    test(
      'polar radial line count is clamped in both grid and label passes',
      () async {
        const size = Size(600, 600);
        Future<int> inkFor(int radialCount) async {
          final config = ResolvedConfig(
            chromeConfig: _legacyTestEngine,
            viewport: const ViewportSpec(
              xMin: -10,
              xMax: 10,
              yMin: -10,
              yMax: 10,
              lockAspectRatio: true,
            ),
            grid: PolarGrid(
              radialLineCount: radialCount,
              showMinor: false,
              showRadiusLabels: false,
              color: const Color(0xFFFFFFFF),
            ),
            theme: PlotTheme.light().copyWith(
              axisColor: const Color(0xFF000000),
            ),
          );
          final ctx = PlotRenderContext(config, const PanZoom(), size);
          final recorder = PictureRecorder();
          final canvas = Canvas(recorder);
          canvas.drawRect(
            Offset.zero & size,
            Paint()..color = const Color(0xFFFFFFFF),
          );
          GridRenderer.drawGrid(canvas, ctx);
          GridRenderer.drawPolarAngleLabels(canvas, ctx);
          final image = await recorder.endRecording().toImage(
            size.width.toInt(),
            size.height.toInt(),
          );
          addTearDown(image.dispose);
          final data = await image.toByteData(format: ImageByteFormat.rawRgba);
          return countDarkPixels(data!.buffer.asUint8List(), size);
        }

        expect(await inkFor(1000), await inkFor(72));
      },
    );

    test(
      'polar angle labels remain visible in a compact square viewport',
      () async {
        const size = Size(490, 440);
        final config = ResolvedConfig(
          chromeConfig: _legacyTestEngine,
          viewport: const ViewportSpec(
            xMin: -1.1,
            xMax: 1.1,
            yMin: -1.1,
            yMax: 1.1,
            lockAspectRatio: true,
          ),
          grid: const PolarGrid(
            color: Color(0xFFFFFFFF),
            minorColor: Color(0xFFFFFFFF),
            showRadiusLabels: false,
          ),
          theme: PlotTheme.light().copyWith(axisColor: const Color(0xFF000000)),
        );
        final ctx = PlotRenderContext(config, const PanZoom(), size);
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder)
          ..drawRect(
            Offset.zero & size,
            Paint()..color = const Color(0xFFFFFFFF),
          );
        GridRenderer.drawPolarAngleLabels(canvas, ctx);
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        addTearDown(image.dispose);
        final data = await image.toByteData(format: ImageByteFormat.rawRgba);

        expect(
          countDarkPixels(data!.buffer.asUint8List(), size),
          greaterThan(0),
          reason: 'a compact polar plot must retain angular orientation labels',
        );
      },
    );

    test('isometric grid is clipped to dataRect (no axis-area leak)', () async {
      // Non-zero plotPadding shrinks dataRect below the canvas size, so
      // there's a strip of background pixels between dataRect and the
      // canvas edge. An unclipped isometric line would over-extend past
      // the world rect and bleed ink into that strip.
      const size = Size(400, 400);
      const padding = EdgeInsets.fromLTRB(40, 40, 40, 40);
      final config = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: true,
        ),
        grid: const IsometricGrid(
          color: Color(0xFF000000),
          lineWidth: 2,
          spacing: 1,
        ),
        theme: PlotTheme(padding: padding),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      GridRenderer.drawGrid(canvas, ctx);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = data!.buffer.asUint8List();

      // Sample a row of pixels just outside dataRect.right and another
      // just below dataRect.bottom — the canvas-level clipRect in
      // _drawIsometricGrid should keep these background-white.
      int pixelR(int x, int y) {
        final off = (y * size.width.toInt() + x) * 4;
        return bytes[off];
      }

      final dataRect = ctx.dataRect;
      final paddingStripX = dataRect.right.toInt() + 2;
      final paddingStripY = dataRect.bottom.toInt() + 2;
      final midY = (size.height / 2).toInt();

      var leaked = 0;
      for (var x = paddingStripX; x < size.width.toInt(); x++) {
        if (pixelR(x, midY) < 128) leaked++;
      }
      for (var y = paddingStripY; y < size.height.toInt(); y++) {
        if (pixelR(dataRect.left.toInt() + 2, y) < 128) leaked++;
      }
      expect(
        leaked,
        equals(0),
        reason:
            'isometric grid must not leak ink into the plotPadding '
            'strip outside dataRect',
      );
    });

    test('sticky-edge labels are offset from the tick (no overlap)', () async {
      // When a label can't fit in its natural position (axis at the
      // canvas edge), the renderer pulls it inward by
      // [_stickyEdgeOffset] (= 2*tickSize) pixels so the tick at the
      // axis stays visible. Verify:
      //   - Y-axis (left): topmost Y tick visible at xAxisX, label
      //     to the right of it.
      //   - X-axis (bottom): rightmost X tick visible at xAxisY,
      //     label above it.
      // The padding is too narrow for labels outside the plot area.
      const size = Size(400, 400);
      const padding = EdgeInsets.all(19);
      final config = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: 0,
          xMax: 10,
          yMin: 0,
          yMax: 10,
          lockAspectRatio: true,
        ),
        grid: PlotGrid.none,
        xAxis: AxisStyle(color: const Color(0xFF000000)),
        yAxis: AxisStyle(color: const Color(0xFF000000)),
        theme: PlotTheme(padding: padding),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      LabelRenderer.drawLabels(canvas, ctx);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = data!.buffer.asUint8List();

      int pixelR(int x, int y) {
        final off = (y * size.width.toInt() + x) * 4;
        return bytes[off];
      }

      // --- Y-axis (left sticky) ---
      // The Y-axis line is at x=19, topmost Y tick spans
      // xAxisX ± tickSize = 3 px around the axis (x in [17, 23]).
      var yTickInk = 0;
      for (var x = 17; x < 24; x++) {
        for (var y = 20; y < 380; y++) {
          if (pixelR(x, y) < 128) yTickInk++;
        }
      }
      expect(
        yTickInk,
        greaterThan(0),
        reason: 'Y-axis tick must be visible at the left edge',
      );

      // Label sits to the right of the tick (labelX = dataLeft +
      // offset = 26 with offset=6).
      var yLabelInk = 0;
      for (var x = 26; x < 60; x++) {
        for (var y = 20; y < 380; y++) {
          if (pixelR(x, y) < 128) yLabelInk++;
        }
      }
      expect(
        yLabelInk,
        greaterThan(0),
        reason: 'Y-axis label must be visible after the sticky offset',
      );

      // --- X-axis (bottom sticky) ---
      // The X-axis line is at y=381. Tick spans yAxisY ± tickSize
      // = 3 px (y in [377, 383]). Label must sit ABOVE the tick
      // with a gap of [_stickyEdgeOffset] = 6 px.
      var xTickInk = 0;
      for (var y = 377; y < 384; y++) {
        for (var x = 20; x < 380; x++) {
          if (pixelR(x, y) < 128) xTickInk++;
        }
      }
      expect(
        xTickInk,
        greaterThan(0),
        reason: 'X-axis tick must be visible at the bottom edge',
      );

      // X-axis labels appear at y in [labelY, labelY+height].
      // For offset=6 and tickSize=3, labelY = dataBottom - height
      // - tickSize - offset (approx. 359 for default font).
      var xLabelInk = 0;
      for (var y = 350; y < 372; y++) {
        for (var x = 20; x < 380; x++) {
          if (pixelR(x, y) < 128) xLabelInk++;
        }
      }
      expect(
        xLabelInk,
        greaterThan(0),
        reason: 'X-axis label must be offset above the tick (gap = stickyEdgeOffset)',
      );

      // Gap between label bottom and tick top must be empty.
      var xGapInk = 0;
      for (var y = 372; y < 377; y++) {
        for (var x = 20; x < 380; x++) {
          if (pixelR(x, y) < 128) xGapInk++;
        }
      }
      expect(
        xGapInk,
        equals(0),
        reason: 'no label ink in the gap between X label and X tick',
      );
    });

    // Regression: log-scale decade grid lines were previously passed
    // to ctx.mapX as log-space values, but mapX log-transforms again
    // internally — every decade line landed off-canvas and was
    // clipped, so a log plot rendered NO vertical decade grid lines.
    // This test pins the canvas position of the 10^2 = 100 decade
    // line to the midpoint of a [10, 1000] log-X viewport.
    test('log-X grid renders decade lines at their canvas position', () async {
      const size = Size(400, 400);
      final config = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: 10,
          xMax: 1000,
          yMin: 1,
          yMax: 100,
          lockAspectRatio: false,
        ),
        grid: const CartesianGrid(color: Color(0xFF000000), lineWidth: 1),
        scale: const ScaleSpec(
          xScale: ScaleType.logarithmic,
          yScale: ScaleType.logarithmic,
        ),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      GridRenderer.drawGrid(canvas, ctx);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = data!.buffer.asUint8List();

      int pixelR(int x, int y) => bytes[(y * size.width.toInt() + x) * 4];

      // The 10^2 = 100 decade line maps to the horizontal midpoint of
      // dataRect. Sample a ±1px column there and count dark pixels —
      // a full-height vertical line should produce well over 100.
      final int decadeX = ctx.mapX(100).round();
      var verticalInk = 0;
      for (
        var y = ctx.dataRect.top.toInt();
        y < ctx.dataRect.bottom.toInt();
        y++
      ) {
        for (var dx = -1; dx <= 1; dx++) {
          if (pixelR(decadeX + dx, y) < 128) {
            verticalInk++;
            break;
          }
        }
      }
      expect(
        verticalInk,
        greaterThan(100),
        reason:
            'log-X decade line at 100 should render as a vertical line at '
            'canvas x=$decadeX (midpoint), but only $verticalInk ink rows found',
      );
    });

    // Regression: log-X axis tick labels were passed to ctx.mapX as
    // log-space decade values, which mapX log-transforms AGAIN — every
    // label landed off-canvas and was skipped. With the fix,
    // ctx.mapX(Transforms.pow10(decade)) places labels correctly.
    test('log-X axis labels render at their canvas position', () async {
      const size = Size(400, 400);
      final config = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: 10,
          xMax: 1000,
          yMin: 0,
          yMax: 10,
          lockAspectRatio: false,
        ),
        grid: PlotGrid.none,
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        theme: PlotTheme(padding: const EdgeInsets.all(20)),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      LabelRenderer.drawLabels(canvas, ctx);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = data!.buffer.asUint8List();

      // The "10²" label sits at canvasX = mapX(100) ≈ 200. With the
      // axis at the bottom edge, sticky pulls the label up to ~y=359.
      // Scan a wide region around the label x to find its ink.
      final int labelX = ctx.mapX(100).round();
      var labelInk = 0;
      for (var y = 350; y < 400; y++) {
        for (var dx = -20; dx <= 20; dx++) {
          final x = labelX + dx;
          if (x < 0 || y < 0 || x >= size.width || y >= size.height) continue;
          if (bytes[(y * size.width.toInt() + x) * 4] < 128) labelInk++;
        }
      }
      expect(
        labelInk,
        greaterThan(0),
        reason:
            'log-X "10²" label should render near canvas x=$labelX, '
            'but found $labelInk dark pixels in the label strip '
            '(double-transform bug?)',
      );
    });

    // Regression: sticky-edge label offset referenced dataBottom instead
    // of xAxisY. When the axis line sat above the bottom edge (e.g.
    // yMin=-0.5), the label-tick gap went negative and the label
    // overlapped the tick. With the fix, the gap is always exactly
    // _stickyEdgeOffset (6px) regardless of where y=0 sits.
    test(
      'sticky X-label clears the tick when axis is above bottom edge',
      () async {
        const size = Size(400, 400);
        // yMin=-0.5 puts y=0 near (but not at) the bottom edge, so
        // sticky triggers with xAxisY < dataBottom — the case where the
        // old dataBottom-referenced formula overlapped the tick.
        final config = ResolvedConfig(
          chromeConfig: _legacyTestEngine,
          viewport: const ViewportSpec(
            xMin: 0,
            xMax: 10,
            yMin: -0.5,
            yMax: 10,
            lockAspectRatio: false,
          ),
          grid: PlotGrid.none,
          xAxis: AxisStyle(color: const Color(0xFF000000)),
          yAxis: AxisStyle(color: const Color(0xFF000000)),
          theme: PlotTheme(padding: const EdgeInsets.all(20)),
        );
        final ctx = PlotRenderContext(config, const PanZoom(), size);

        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        LabelRenderer.drawLabels(canvas, ctx);
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        addTearDown(image.dispose);
        final data = await image.toByteData(format: ImageByteFormat.rawRgba);
        final bytes = data!.buffer.asUint8List();

        int pixelR(int x, int y) => bytes[(y * size.width.toInt() + x) * 4];

        final double xAxisY = ctx.mapY(0);
        // The tick spans [xAxisY - tickSize, xAxisY + tickSize].
        // The row just ABOVE the tick top should have NO label ink
        // (the label is pulled up to clear by _stickyEdgeOffset = 6).
        // With the old buggy formula (referencing dataBottom), the label
        // overlapped into this row.
        final int gapRow = (xAxisY - PlotConstants.tickSize - 1).round();
        // Sample around x = mapX(5) (the "5" label position), well away
        // from the Y-axis labels at x < 30.
        final int labelX = ctx.mapX(5).round();

        var overlapInk = 0;
        for (var dx = -15; dx <= 15; dx++) {
          if (pixelR(labelX + dx, gapRow) < 128) overlapInk++;
        }
        expect(
          overlapInk,
          equals(0),
          reason:
              'X-axis label should not overlap the tick at gap row $gapRow '
              '(xAxisY=$xAxisY). Found $overlapInk dark pixels — sticky '
              'offset is referencing the wrong edge.',
        );
      },
    );

    // Regression: extreme zoom-out (AxisStyle.step forced tiny in a
    // huge viewport) previously iterated (range/step)² times through
    // the dot loop. Pre-fix with step=0.001 in a 2e6 range would
    // run ~4e18 iterations and time out the test. _lineCountForRange
    // now caps row/col counts to ≤ dataRect/minPixelGap each, so the
    // renderer completes in milliseconds and produces bounded ink
    // (most dots fall outside dataRect and are clipped).
    test('dots grid caps row/col counts at extreme zoom-out', () async {
      const size = Size(400, 400);
      final config = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: -1000000,
          xMax: 1000000,
          yMin: -1000000,
          yMax: 1000000,
          lockAspectRatio: true,
        ),
        xAxis: const AxisStyle(step: 0.001),
        yAxis: const AxisStyle(step: 0.001),
        grid: const DotGrid(color: Color(0xFF000000), dotRadius: 2),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      final stopwatch = Stopwatch()..start();
      GridRenderer.drawGrid(canvas, ctx);
      stopwatch.stop();
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = data!.buffer.asUint8List();
      // Passing this test at all is the regression check — pre-fix
      // hangs the test runner with unbounded iteration. Bound the
      // asserts so a future regression is also caught by a count
      // check, not just a timeout.
      expect(
        stopwatch.elapsedMilliseconds,
        lessThan(2000),
        reason: 'extreme zoom-out must not iterate unboundedly',
      );
      expect(
        countDarkPixels(bytes, size),
        lessThan(size.width * size.height / 5),
        reason: 'widened rows and columns keep the dots apart',
      );
    });

    // Regression: extreme zoom-out on an isometric grid previously
    // iterated across thousands of parallel lines per set. The
    // perpendicular pixel gap is now capped per-line-set via
    // _lineCountForRange so a sparse fall-back set renders instead
    // of an aliased haze (matches cartesian/polar behaviour).
    test('isometric grid caps line count at extreme zoom-out', () async {
      const size = Size(400, 400);
      final config = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: -1000000,
          xMax: 1000000,
          yMin: -1000000,
          yMax: 1000000,
          lockAspectRatio: true,
        ),
        xAxis: const AxisStyle(step: 0.001),
        yAxis: const AxisStyle(step: 0.001),
        grid: const IsometricGrid(color: Color(0xFF000000), lineWidth: 1.5),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      GridRenderer.drawGrid(canvas, ctx);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = data!.buffer.asUint8List();
      final dark = countDarkPixels(bytes, size);
      expect(
        dark,
        greaterThan(0),
        reason:
            'extreme zoom-out should still render a sparse fall-back '
            'set of isometric lines, not nothing',
      );
      expect(
        dark,
        lessThan(size.width * size.height * 0.95),
        reason:
            'extreme zoom-out must cap line count so it does not '
            'render thousands of aliased lines',
      );
    });

    // Regression: log-scale X axis with a wide log span previously
    // drew 8 sub-decade lines per decade even when they'd alias
    // into a haze. The 8→9 sub-decade pair (tightest at log10(9/8))
    // is now sampled once and the whole sub-decade skipped if it's
    // < _minPixelGap. Both X and Y are log so the Y grid is
    // identical between configs (same range, same density) and
    // doesn't add ink variance to the comparison.
    test('log-X grid skips sub-decade lines at extreme zoom-out', () async {
      const size = Size(400, 400);
      const darkGrid = CartesianGrid(
        color: Color(0xFF000000),
        lineWidth: 1,
        minorColor: Color(0xFF000000),
        minorLineWidth: 1,
      );

      // Extreme X logSpan = 12 → decade ~33 px → sub-decade ~1.7 px
      // (below _minPixelGap, must skip).
      final extremeConfig = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: 0.000001,
          xMax: 1000000,
          yMin: 1,
          yMax: 100,
          lockAspectRatio: false,
        ),
        grid: darkGrid,
        scale: const ScaleSpec(
          xScale: ScaleType.logarithmic,
          yScale: ScaleType.logarithmic,
        ),
      );
      // Moderate X logSpan = 2 → sub-decade ~10 px (above threshold).
      final moderateConfig = ResolvedConfig(
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: 1,
          xMax: 100,
          yMin: 1,
          yMax: 100,
          lockAspectRatio: false,
        ),
        grid: darkGrid,
        scale: const ScaleSpec(
          xScale: ScaleType.logarithmic,
          yScale: ScaleType.logarithmic,
        ),
      );

      Future<int> inkFor(ResolvedConfig config) async {
        final ctx = PlotRenderContext(config, const PanZoom(), size);
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        GridRenderer.drawGrid(canvas, ctx);
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        addTearDown(image.dispose);
        final data = await image.toByteData(format: ImageByteFormat.rawRgba);
        return countDarkPixels(data!.buffer.asUint8List(), size);
      }

      final extremeInk = await inkFor(extremeConfig);
      final moderateInk = await inkFor(moderateConfig);
      expect(
        extremeInk,
        lessThan(moderateInk),
        reason:
            'extreme zoom-out log-X grid should skip sub-decades '
            '($extremeInk ink vs $moderateInk moderate)',
      );
    });

    test('PlotChromeConfig.standard preserves explicit minorColor and subMinorColor', () async {
      const size = Size(400, 400);
      final config = ResolvedConfig(
        chromeConfig: PlotChromeConfig.standard,
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: true,
        ),
        grid: const CartesianGrid(
          color: Color(0xFF00AA00),
          minorColor: Color(0xFFFF0000),
          subMinorColor: Color(0xFF0000FF),
          showSubMinor: true,
          minorSubdivisions: 4,
          lineWidth: 2,
          minorLineWidth: 2,
          subMinorLineWidth: 2,
        ),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      GridRenderer.drawGrid(canvas, ctx);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = data!.buffer.asUint8List();

      var greenMajor = 0;
      var redMinor = 0;
      var blueSubMinor = 0;
      for (var i = 0; i < bytes.length; i += 4) {
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        if (g > r + 40 && g > b + 40) greenMajor++;
        if (r > g + 40 && r > b + 40) redMinor++;
        if (b > r + 40 && b > g + 40) blueSubMinor++;
      }

      expect(greenMajor, greaterThan(0));
      expect(redMinor, greaterThan(0));
      expect(blueSubMinor, greaterThan(0));
    });

    test(
      'default light and dark grids paint visible major and minor pixels',
      () async {
        const size = Size(240, 240);
        for (final theme in [PlotTheme.light(), PlotTheme.dark()]) {
          final config = ResolvedConfig(
            theme: theme,
            viewport: const ViewportSpec(
              xMin: -4,
              xMax: 4,
              yMin: -4,
              yMax: 4,
              lockAspectRatio: true,
            ),
            grid: const CartesianGrid(minorSubdivisions: 2),
          );
          final ctx = PlotRenderContext(config, const PanZoom(), size);
          final recorder = PictureRecorder();
          final canvas = Canvas(recorder);
          canvas.drawRect(
            Offset.zero & size,
            Paint()..color = theme.backgroundColor,
          );
          GridRenderer.drawGrid(canvas, ctx);
          final picture = recorder.endRecording();
          final image = await picture.toImage(
            size.width.toInt(),
            size.height.toInt(),
          );
          addTearDown(image.dispose);
          final data = await image.toByteData(format: ImageByteFormat.rawRgba);
          final bytes = data!.buffer.asUint8List();

          final bg = theme.backgroundColor;
          final bgR = (bg.r * 255).round();
          final bgG = (bg.g * 255).round();
          final bgB = (bg.b * 255).round();

          bool hasInkAtX(int x) {
            final idx = ((size.height ~/ 2) * size.width.toInt() + x) * 4;
            final dr = (bytes[idx] - bgR).abs();
            final dg = (bytes[idx + 1] - bgG).abs();
            final db = (bytes[idx + 2] - bgB).abs();
            return dr + dg + db > 15;
          }

          final spacing = ctx.xGridSpacing;
          final majorX = ctx.mapX(spacing).round().clamp(0, 239);
          final minorX = ctx.mapX(spacing * 0.5).round().clamp(0, 239);
          expect(
            hasInkAtX(majorX) || hasInkAtX(majorX - 1) || hasInkAtX(majorX + 1),
            isTrue,
            reason: 'major grid line should be visible at x=$majorX',
          );
          expect(
            hasInkAtX(minorX) || hasInkAtX(minorX - 1) || hasInkAtX(minorX + 1),
            isTrue,
            reason: 'minor grid line should be visible at x=$minorX',
          );
        }
      },
    );
  });

  group('world-anchored grid dashes', () {
    List<({double start, double end})> contourIntervalsX(Path path) {
      final out = <({double start, double end})>[];
      for (final m in path.computeMetrics()) {
        final s = m.getTangentForOffset(0)!.position.dx;
        final e = m.getTangentForOffset(m.length)!.position.dx;
        out.add((start: s, end: e));
      }
      return out;
    }

    List<({double start, double end})> contourIntervalsY(Path path) {
      final out = <({double start, double end})>[];
      for (final m in path.computeMetrics()) {
        final s = m.getTangentForOffset(0)!.position.dy;
        final e = m.getTangentForOffset(m.length)!.position.dy;
        out.add((start: s, end: e));
      }
      return out;
    }

    test(
      'horizontal dashed segments shift by +dx when anchor shifts by +dx',
      () {
        const segs = [(start: Offset(0, 50), end: Offset(100, 50))];
        final p0 = dashedLineSegmentsPath(segs, const [
          6,
          4,
        ], anchor: const Offset(30, 50));
        final p2 = dashedLineSegmentsPath(segs, const [
          6,
          4,
        ], anchor: const Offset(32, 50));
        final d0 = contourIntervalsX(p0);
        final d2 = contourIntervalsX(p2);
        // Compare interior dashes (clip-edge dashes may split at 0 and 100).
        expect(d0.length, greaterThan(4));
        for (var i = 1; i < d0.length - 1; i++) {
          expect(d2[i].start - d0[i].start, closeTo(2.0, 1e-6));
          expect(d2[i].end - d0[i].end, closeTo(2.0, 1e-6));
        }
      },
    );

    test('vertical dashed segments shift by +dy when anchor shifts by +dy', () {
      const segs = [(start: Offset(50, 0), end: Offset(50, 100))];
      final p0 = dashedLineSegmentsPath(segs, const [
        6,
        4,
      ], anchor: const Offset(50, 30));
      final p3 = dashedLineSegmentsPath(segs, const [
        6,
        4,
      ], anchor: const Offset(50, 33));
      final d0 = contourIntervalsY(p0);
      final d3 = contourIntervalsY(p3);
      expect(d0.length, greaterThan(4));
      for (var i = 1; i < d0.length - 1; i++) {
        expect(d3[i].start - d0[i].start, closeTo(3.0, 1e-6));
        expect(d3[i].end - d0[i].end, closeTo(3.0, 1e-6));
      }
    });

    test('prepending another segment does not shift anchored dashes', () {
      const target = (start: Offset(0, 50), end: Offset(100, 50));
      const extra = (start: Offset(0, 20), end: Offset(33, 20));
      const anchor = Offset(25, 25);

      final single = dashedLineSegmentsPath(
        [target],
        const [6, 4],
        anchor: anchor,
      );
      final withPrefix = dashedLineSegmentsPath(
        [extra, target],
        const [6, 4],
        anchor: anchor,
      );

      final singleXs = contourIntervalsX(single);
      final targetInMulti = contourIntervalsX(withPrefix).where((iv) {
        // Only the `target` line spans x > 33.
        return iv.end > 35;
      }).toList();
      expect(
        targetInMulti.length,
        equals(singleXs.where((iv) => iv.end > 35).length),
      );
      final base = singleXs.where((iv) => iv.end > 35).toList();
      for (var i = 0; i < base.length; i++) {
        expect(targetInMulti[i].start, closeTo(base[i].start, 1e-6));
        expect(targetInMulti[i].end, closeTo(base[i].end, 1e-6));
      }
    });

    test(
      'diagonal segment keeps world-point dashes invariant under pan and clip',
      () {
        // Shift both segment and anchor by (15, -7): dashes must shift by (15, -7).
        const segA = (start: Offset(10, 20), end: Offset(90, 60));
        const anchorA = Offset(40, 35);
        const shift = Offset(15, -7);
        final pathA = dashedLineSegmentsPath(
          [segA],
          const [6, 4],
          anchor: anchorA,
        );
        final pathB = dashedLineSegmentsPath(
          [(start: segA.start + shift, end: segA.end + shift)],
          const [6, 4],
          anchor: anchorA + shift,
        );

        final metricsA = pathA.computeMetrics().toList();
        final metricsB = pathB.computeMetrics().toList();
        expect(metricsB.length, equals(metricsA.length));
        for (var i = 0; i < metricsA.length; i++) {
          final sA = metricsA[i].getTangentForOffset(0)!.position;
          final sB = metricsB[i].getTangentForOffset(0)!.position;
          expect(sB.dx - sA.dx, closeTo(shift.dx, 1e-4));
          expect(sB.dy - sA.dy, closeTo(shift.dy, 1e-4));
        }

        // Clipping segment.start along the line by 1/5th period keeps interior dashes in place.
        final dx = segA.end.dx - segA.start.dx;
        final dy = segA.end.dy - segA.start.dy;
        final len = Offset(dx, dy).distance;
        final clip = Offset(dx / len * 2.0, dy / len * 2.0);
        final pathClipped = dashedLineSegmentsPath(
          [(start: segA.start + clip, end: segA.end)],
          const [6, 4],
          anchor: anchorA,
        );
        final metricsClipped = pathClipped.computeMetrics().toList();
        expect(
          metricsClipped[1].getTangentForOffset(0)!.position.dx,
          closeTo(metricsA[1].getTangentForOffset(0)!.position.dx, 1e-4),
        );
      },
    );

    test('non-finite anchor falls back cleanly without throwing', () {
      const segs = [(start: Offset(0, 10), end: Offset(60, 10))];
      for (final badAnchor in const [
        Offset(double.nan, 0),
        Offset(0, double.infinity),
      ]) {
        final p = dashedLineSegmentsPath(segs, const [6, 4], anchor: badAnchor);
        expect(p.computeMetrics().isNotEmpty, isTrue);
      }
    });

    test('Cartesian dashed grid pixels shift horizontally with panX', () async {
      const size = Size(400, 400);
      // Viewport [-10, 10] with default padding or zero padding: let's set
      // zero padding on a known theme so mapX is exact: 400px / 20 units = 20 px/unit.
      final theme = PlotTheme.light().copyWith(padding: EdgeInsets.zero);
      final config = ResolvedConfig(
        theme: theme,
        chromeConfig: _legacyTestEngine,
        viewport: const ViewportSpec(
          xMin: -10,
          xMax: 10,
          yMin: -10,
          yMax: 10,
          lockAspectRatio: false,
        ),
        grid: const CartesianGrid(
          color: Color(0xFF000000),
          lineWidth: 2,
          lineStyle: PlotLineStyle.dashed,
          showMinor: false,
        ),
      );

      // 4 px horizontal pan = 0.2 world units at 20 px/unit = half a [4, 4] period!
      final bytes0 = await () async {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        GridRenderer.drawGrid(
          canvas,
          PlotRenderContext(config, const PanZoom(), size),
        );
        final img = await recorder.endRecording().toImage(400, 400);
        addTearDown(img.dispose);
        return (await img.toByteData(format: ImageByteFormat.rawRgba))!.buffer
            .asUint8List();
      }();

      final bytesPan = await () async {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        GridRenderer.drawGrid(
          canvas,
          PlotRenderContext(config, const PanZoom(panX: -0.2), size),
        );
        final img = await recorder.endRecording().toImage(400, 400);
        addTearDown(img.dispose);
        return (await img.toByteData(format: ImageByteFormat.rawRgba))!.buffer
            .asUint8List();
      }();

      // Sample along horizontal grid line y = 0 (canvasY = 200), avoiding x = 0 intersection.
      bool isDark(Uint8List b, int x, int y) {
        final off = (y * 400 + x) * 4;
        return b[off] < 128;
      }

      var flips = 0;
      for (var x = 220; x < 300; x++) {
        if (isDark(bytes0, x, 200) != isDark(bytesPan, x, 200)) {
          flips++;
        }
      }
      // Shifting by half a [4, 4] dash period must invert most dash pixels along y=0.
      expect(
        flips,
        greaterThan(50),
        reason: 'dashed grid line pattern must pan with world coordinates',
      );
    });
  });
}
