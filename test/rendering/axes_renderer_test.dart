import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/axes/axes_renderer.dart';
import 'package:plotter/src/rendering/axes/label_renderer.dart';

void main() {
  Future<Uint8List> renderAxisLine({
    required AxisStyle xAxis,
    required AxisStyle yAxis,
    required SecondaryAxisSpec? rightYAxis,
    Size size = const Size(400, 400),
    Color background = const Color(0xFFFFFFFF),
    ViewportSpec viewport = const ViewportSpec(
      xMin: -5,
      xMax: 5,
      yMin: -5,
      yMax: 5,
      lockAspectRatio: true,
    ),
    ScaleSpec scale = const ScaleSpec(),
  }) async {
    final config = ResolvedConfig(
      viewport: viewport,
      grid: PlotGrid.none,
      xAxis: xAxis,
      yAxis: yAxis,
      rightYAxis: rightYAxis,
      scale: scale,
    );
    final ctx = PlotRenderContext(config, const PanZoom(), size);
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    AxesRenderer.drawAxesLines(canvas, ctx);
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
    var count = 0;
    for (var i = 0; i < bytes.length; i += 4) {
      if (bytes[i] < 128) count++;
    }
    return count;
  }

  /// Counts dark pixels in a column band [xMin..xMax] across the full
  /// height. Used to verify horizontal axis clipping (spineExtent=positive
  /// should leave ink only on the right of x=0).
  int countDarkPixelsInBand(
    Uint8List bytes,
    Size size, {
    required int xMin,
    required int xMax,
  }) {
    var count = 0;
    final w = size.width.toInt();
    for (var y = 0; y < size.height.toInt(); y++) {
      for (var x = xMin; x < xMax; x++) {
        final off = (y * w + x) * 4;
        if (bytes[off] < 128) count++;
      }
    }
    return count;
  }

  /// Counts dark pixels in a row band [yMin..yMax] across the full
  /// width. Used to verify horizontal spine pinning (X axis at the
  /// top/bottom data edge when y=0 is out of view).
  int countDarkPixelsInRowBand(
    Uint8List bytes,
    Size size, {
    required int yMin,
    required int yMax,
  }) {
    var count = 0;
    final w = size.width.toInt();
    for (var y = yMin; y < yMax; y++) {
      for (var x = 0; x < w; x++) {
        final off = (y * w + x) * 4;
        if (bytes[off] < 128) count++;
      }
    }
    return count;
  }

  group('AxisStyle.lineStyle', () {
    test('defaults to solid for both axes', () {
      expect(AxisStyle().lineStyle, PlotLineStyle.solid);
      expect(
        const SecondaryAxisSpec(yMin: 0, yMax: 1).style.lineStyle,
        PlotLineStyle.solid,
      );
    });

    test('copyWith preserves lineStyle (or overrides it)', () {
      const base = AxisStyle();
      expect(base.copyWith().lineStyle, PlotLineStyle.solid);
      expect(
        base.copyWith(lineStyle: PlotLineStyle.dashed).lineStyle,
        PlotLineStyle.dashed,
      );
    });
  });

  group('AxisStyle.arrowHead', () {
    test('defaults to triangle', () {
      expect(AxisStyle().arrowHead, ArrowHeadStyle.triangle);
    });

    test('copyWith preserves or overrides arrowHead', () {
      const base = AxisStyle();
      expect(base.copyWith().arrowHead, ArrowHeadStyle.triangle);
      expect(
        base.copyWith(arrowHead: ArrowHeadStyle.chevron).arrowHead,
        ArrowHeadStyle.chevron,
      );
    });
  });

  group('AxesRenderer.drawAxesLines', () {
    test(
      'dashed axis spine renders less ink than solid (same colour/width)',
      () async {
        const size = Size(400, 400);
        const blackAxis = AxisStyle(color: Color(0xFF000000));
        final solidBytes = await renderAxisLine(
          xAxis: blackAxis,
          yAxis: blackAxis,
          rightYAxis: null,
        );
        final dashedBytes = await renderAxisLine(
          xAxis: blackAxis.copyWith(lineStyle: PlotLineStyle.dashed),
          yAxis: blackAxis.copyWith(lineStyle: PlotLineStyle.dashed),
          rightYAxis: null,
        );
        final solidInk = countDarkPixels(solidBytes, size);
        final dashedInk = countDarkPixels(dashedBytes, size);
        // Regression: previously _drawSpine forgot
        // `..style = PaintingStyle.stroke`, so canvas.drawPath on the
        // dashed path filled an empty 1-segment interior — zero ink.
        expect(
          dashedInk,
          greaterThan(0),
          reason:
              'dashed axes must actually render ink (regression: paint '
              'style defaulted to fill)',
        );
        expect(
          dashedInk,
          lessThan(solidInk),
          reason:
              'dashed axes should leave less ink than solid '
              '($dashedInk < $solidInk)',
        );
      },
    );

    test('chevron arrowhead leaves the triangle interior hollow', () async {
      const size = Size(400, 400);
      const blackAxis = AxisStyle(
        color: Color(0xFF000000),
        arrows: ArrowDirection.both,
      );
      // The negative arrowhead sits at xStart = dataLeft = 0 (apex
      // (0,200), base (10,197)/(10,203)). The triangle FILLS the
      // interior; the chevron draws two strokes along the diagonals
      // and leaves the y=200 row (the gap between the two strokes)
      // empty.
      final triangleBytes = await renderAxisLine(
        xAxis: blackAxis,
        yAxis: const AxisStyle(showSpine: false),
        rightYAxis: null,
      );
      final chevronBytes = await renderAxisLine(
        xAxis: blackAxis.copyWith(arrowHead: ArrowHeadStyle.chevron),
        yAxis: const AxisStyle(showSpine: false),
        rightYAxis: null,
      );

      // The chevron extends OUTSIDE the wedge's straight edges —
      // the wider wing spread (width=6, vs the triangle's width/2=3)
      // pulls the stroke centers further from the spine, so they sit
      // OUTSIDE the triangle's edges. At x=5 the negative-arrow chevron
      // stroke centerlines land at y=197 (upper) and y=203 (lower); the
      // triangle's edges at x=5 are y=198.5/201.5. Sample those centers
      // — fully inside the chevron stroke, above/below the triangle.
      // Also catches the narrow-chevron regression where the wings were
      // too close to the triangle's edges to look like a ">".
      int inkAtShoulder(Uint8List bytes, int x, int y) {
        final o = (y * size.width.toInt() + x) * 4;
        return bytes[o] < 128 ? 1 : 0;
      }

      expect(
        inkAtShoulder(chevronBytes, 5, 197),
        greaterThan(0),
        reason: 'chevron upper wing must reach (5, 197)',
      );
      expect(
        inkAtShoulder(triangleBytes, 5, 197),
        equals(0),
        reason: 'triangle must not extend past its wedge to y=197',
      );
      expect(
        inkAtShoulder(chevronBytes, 5, 203),
        greaterThan(0),
        reason: 'chevron lower wing must reach (5, 203)',
      );
      expect(
        inkAtShoulder(triangleBytes, 5, 203),
        equals(0),
        reason: 'triangle must not extend past its wedge to y=203',
      );
    });

    test('right-Y axis honours its own lineStyle independently', () async {
      const size = Size(400, 400);
      const blackAxis = AxisStyle(color: Color(0xFF000000));
      const solidRya = SecondaryAxisSpec(yMin: -5, yMax: 5, style: blackAxis);
      final solidBytes = await renderAxisLine(
        xAxis: blackAxis,
        yAxis: blackAxis,
        rightYAxis: solidRya,
      );
      final dashedBytes = await renderAxisLine(
        xAxis: blackAxis,
        yAxis: blackAxis,
        rightYAxis: solidRya.copyWith(
          style: solidRya.style.copyWith(lineStyle: PlotLineStyle.dashed),
        ),
      );
      final solidInk = countDarkPixels(solidBytes, size);
      final dashedInk = countDarkPixels(dashedBytes, size);
      expect(
        dashedInk,
        greaterThan(0),
        reason: 'dashed right-Y axis must actually render ink',
      );
      expect(
        dashedInk,
        lessThan(solidInk),
        reason:
            'dashed right-Y axis should leave less ink than solid '
            '($dashedInk < $solidInk)',
      );
    });
  });

  group('AxisStyle.spineExtent', () {
    test('defaults to both', () {
      expect(AxisStyle().spineExtent, AxisSpineExtent.full);
    });

    test('copyWith preserves spineExtent (or overrides it)', () {
      const base = AxisStyle();
      expect(base.copyWith().spineExtent, AxisSpineExtent.full);
      expect(
        base.copyWith(spineExtent: AxisSpineExtent.positive).spineExtent,
        AxisSpineExtent.positive,
      );
    });

    test(
      'positive X axis draws only on the right of x=0 (canvas x=200)',
      () async {
        const size = Size(400, 400);
        const blackAxis = AxisStyle(color: Color(0xFF000000));
        final bothBytes = await renderAxisLine(
          xAxis: blackAxis,
          yAxis: const AxisStyle(showSpine: false),
          rightYAxis: null,
        );
        final positiveBytes = await renderAxisLine(
          xAxis: blackAxis.copyWith(spineExtent: AxisSpineExtent.positive),
          yAxis: const AxisStyle(showSpine: false),
          rightYAxis: null,
        );
        // The X axis at y=0 sits at canvas y ≈ 200 with strokeWidth 2.
        // Inspect a 4-px-wide band at that row to focus on the spine.
        final leftBoth = countDarkPixelsInBand(
          bothBytes,
          size,
          xMin: 0,
          xMax: 200,
        );
        final rightBoth = countDarkPixelsInBand(
          bothBytes,
          size,
          xMin: 200,
          xMax: 400,
        );
        final leftPositive = countDarkPixelsInBand(
          positiveBytes,
          size,
          xMin: 0,
          xMax: 200,
        );
        final rightPositive = countDarkPixelsInBand(
          positiveBytes,
          size,
          xMin: 200,
          xMax: 400,
        );
        expect(
          leftBoth,
          greaterThan(0),
          reason: 'both halves: left of x=0 must have ink',
        );
        expect(
          rightBoth,
          greaterThan(0),
          reason: 'both halves: right of x=0 must have ink',
        );
        expect(
          leftPositive,
          equals(0),
          reason:
              'positive only: left of x=0 must be empty '
              '(was $leftPositive ink)',
        );
        expect(
          rightPositive,
          greaterThan(0),
          reason: 'positive only: right of x=0 must still have ink',
        );
      },
    );

    test('positive Y axis draws only above y=0 (canvas y=200)', () async {
      const size = Size(400, 400);
      const blackAxis = AxisStyle(color: Color(0xFF000000));
      final positiveBytes = await renderAxisLine(
        xAxis: const AxisStyle(showSpine: false),
        yAxis: blackAxis.copyWith(spineExtent: AxisSpineExtent.positive),
        rightYAxis: null,
      );
      // The Y axis at x=0 sits at canvas x ≈ 200 with strokeWidth 2.
      // Inspect a 4-px-wide column band there, split into upper
      // (positive Y, y < 200) and lower (negative Y, y >= 200).
      var upper = 0;
      var lower = 0;
      for (var y = 0; y < size.height.toInt(); y++) {
        for (var x = 198; x < 202; x++) {
          final off = (y * size.width.toInt() + x) * 4;
          if (positiveBytes[off] < 128) {
            if (y < 200) {
              upper++;
            } else {
              lower++;
            }
          }
        }
      }
      expect(
        upper,
        greaterThan(0),
        reason: 'positive only: above y=0 must have ink',
      );
      expect(
        lower,
        equals(0),
        reason: 'positive only: below y=0 must be empty (was $lower ink)',
      );
    });
  });

  group('LabelRenderer with spineExtent', () {
    Future<Uint8List> renderLabels({
      required AxisStyle xAxis,
      required AxisStyle yAxis,
      Size size = const Size(400, 400),
    }) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: true,
        ),
        grid: PlotGrid.none,
        xAxis: xAxis,
        yAxis: yAxis,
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
      return data!.buffer.asUint8List();
    }

    test(
      'positive X hides ticks + labels on the negative side of x=0',
      () async {
        const size = Size(400, 400);
        // xMin = xMax of the label strip sits below the X axis
        // (y ≈ 200), so the strip picks up labels but not the axis
        // spine itself.
        const stripYMin = 210;
        const stripYMax = 240;
        const halfX = 200;

        const blackAxis = AxisStyle(color: Color(0xFF000000));
        final bothBytes = await renderLabels(
          xAxis: blackAxis,
          yAxis: const AxisStyle(showTickLabels: false),
        );
        final positiveBytes = await renderLabels(
          xAxis: blackAxis.copyWith(spineExtent: AxisSpineExtent.positive),
          yAxis: const AxisStyle(showTickLabels: false),
        );

        final rightBoth = countDarkPixelsInBand(
          bothBytes,
          size,
          xMin: halfX,
          xMax: 400,
        );
        final rightPositive = countDarkPixelsInBand(
          positiveBytes,
          size,
          xMin: halfX,
          xMax: 400,
        );

        // The label band alone is small (4 px below the tick); restrict
        // the count to that strip via a tighter loop.
        var leftBothStrip = 0;
        var leftPositiveStrip = 0;
        for (var y = stripYMin; y < stripYMax; y++) {
          // The "0" label is centered on the axis and reaches a few pixels
          // to its left.
          for (var x = 0; x < halfX - 10; x++) {
            final o = (y * size.width.toInt() + x) * 4;
            if (bothBytes[o] < 128) leftBothStrip++;
            if (positiveBytes[o] < 128) leftPositiveStrip++;
          }
        }
        expect(
          rightBoth,
          greaterThan(0),
          reason: 'baseline (both): right side should have labels',
        );
        expect(
          leftBothStrip,
          greaterThan(0),
          reason: 'baseline (both): left side should have labels',
        );
        expect(
          leftPositiveStrip,
          equals(0),
          reason:
              'positive X must drop negative-side labels '
              '($leftPositiveStrip ink vs $leftBothStrip baseline)',
        );
        // Sanity: positive mode still draws labels on the right.
        expect(
          rightPositive,
          greaterThan(0),
          reason: 'positive X should keep labels on the positive side',
        );
      },
    );

    test(
      'positive X + arrows=both renders one arrow at the positive end only',
      () async {
        const size = Size(400, 400);
        const blackAxis = AxisStyle(
          color: Color(0xFF000000),
          arrows: ArrowDirection.both,
        );
        // In positive mode the spine starts at clamp(yAxisX, …) = 200,
        // so the negative arrowhead would sit at x=200 (apex (200,200),
        // base (210,197)/(210,203)). The fix collapses arrows=both to
        // arrows=positive in this mode, so that triangle must NOT render.
        // Sample the triangle's top corner (x in [207, 211], y in [197, 199])
        // — outside the spine row (y=199-201) and the x=0 tick column
        // (x=200). Without the fix: triangle ink present. With the fix:
        // empty.
        final positiveBytes = await renderAxisLine(
          xAxis: blackAxis.copyWith(spineExtent: AxisSpineExtent.positive),
          yAxis: const AxisStyle(showSpine: false),
          rightYAxis: null,
        );

        int inkInTriangleCorner(Uint8List bytes) {
          var c = 0;
          for (var y = 197; y < 199; y++) {
            for (var x = 207; x < 212; x++) {
              final o = (y * size.width.toInt() + x) * 4;
              if (bytes[o] < 128) c++;
            }
          }
          return c;
        }

        final negArrowInk = inkInTriangleCorner(positiveBytes);
        expect(
          negArrowInk,
          equals(0),
          reason:
              'positive mode + both arrows must drop the negative '
              'arrowhead (was $negArrowInk ink at the triangle corner)',
        );
      },
    );

    test('positive Y hides ticks + labels below y=0', () async {
      const size = Size(400, 400);
      const blackAxis = AxisStyle(color: Color(0xFF000000));

      Future<int> inkLeftOfYAxis(Uint8List bytes) async {
        // Y axis sits at canvas x ≈ 200. Labels are drawn to its left
        // (x in [0, 200)) when there's room.
        var count = 0;
        for (var y = 0; y < size.height.toInt(); y++) {
          for (var x = 0; x < 200; x++) {
            final o = (y * size.width.toInt() + x) * 4;
            if (bytes[o] < 128) count++;
          }
        }
        return count;
      }

      final bothBytes = await renderLabels(
        xAxis: const AxisStyle(showTickLabels: false),
        yAxis: blackAxis,
      );
      final positiveBytes = await renderLabels(
        xAxis: const AxisStyle(showTickLabels: false),
        yAxis: blackAxis.copyWith(spineExtent: AxisSpineExtent.positive),
      );
      final leftBoth = await inkLeftOfYAxis(bothBytes);
      final leftPositive = await inkLeftOfYAxis(positiveBytes);
      expect(
        leftBoth,
        greaterThan(0),
        reason: 'baseline (both): left of Y axis should have labels',
      );
      expect(
        leftPositive,
        lessThan(leftBoth),
        reason:
            'positive Y must drop below-y=0 labels '
            '($leftPositive ink vs $leftBoth baseline)',
      );
    });

    test(
      'showMinorTicks draws smaller ticks at halfway positions (ruler)',
      () async {
        const size = Size(400, 400);

        // Use a viewport + xStep that forces a known ruler layout:
        //   xRange = [-10, 10], xStep = 5 → major ticks at x = -10,
        //   -5, 0, 5, 10. With minorGridSubdivisions: 2 the minor
        //   ticks land at the halfway points (-7.5, -2.5, 2.5, 7.5).
        //   Their canvas x positions:
        //     mapX(-10) = 0, mapX(-7.5) = 50, mapX(-5) = 100,
        //     mapX(-2.5) = 150, mapX(0) = 200, mapX(2.5) = 250,
        //     mapX(5) = 300, mapX(7.5) = 350, mapX(10) = 400.
        // The X axis (mapY(0)) sits at canvas y = 200.
        const rulerGrid = CartesianGrid(minorSubdivisions: 2);
        Future<Uint8List> renderRuler({required bool minor}) async {
          final config = ResolvedConfig(
            viewport: const ViewportSpec(
              xMin: -10,
              xMax: 10,
              yMin: -10,
              yMax: 10,
              lockAspectRatio: true,
            ),
            grid: rulerGrid,
            xAxis: AxisStyle(step: 5, showMinorTicks: minor),
            yAxis: const AxisStyle(showTickLabels: false),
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
          return data!.buffer.asUint8List();
        }

        final withMinor = await renderRuler(minor: true);
        final noMinor = await renderRuler(minor: false);

        // The minor tick at x=2.5 → canvas x=250 extends
        // y in [198.5, 201.5] (tickSize/2 = 1.5 above/below the
        // spine at y=200). The spine itself isn't drawn here
        // (helper only calls LabelRenderer), so a tick shows
        // up as anti-aliased gray pixels in that band — use a
        // lenient "non-white" threshold (< 250) rather than the
        // strict dark-pixel test used elsewhere.
        int nonWhiteAt(Uint8List bytes, int x, int yMin, int yMax) {
          var c = 0;
          for (var y = yMin; y < yMax; y++) {
            final o = (y * size.width.toInt() + x) * 4;
            if (bytes[o] < 250) c++;
          }
          return c;
        }

        // Minor tick at x=2.5 (canvas x=250) — band y in [195, 205].
        final minorColWith = nonWhiteAt(withMinor, 250, 195, 205);
        final minorColWithout = nonWhiteAt(noMinor, 250, 195, 205);
        expect(
          minorColWith,
          greaterThan(minorColWithout),
          reason:
              'showMinorTicks must render a tick at the halfway '
              'position (x=2.5, canvas x=250). '
              'with=$minorColWith, without=$minorColWithout',
        );
        // Major tick at x=5 (canvas x=300) — should be FULLER
        // (tickSize=3, so the band y in [197, 203] catches it).
        final majorCol = nonWhiteAt(withMinor, 300, 197, 203);
        expect(
          majorCol,
          greaterThan(minorColWith),
          reason:
              'major tick at x=5 (canvas x=300) must be longer '
              'than minor tick at x=2.5. major=$majorCol '
              'minor=$minorColWith',
        );
      },
    );

    test('showMinorTicks defaults to false', () {
      expect(AxisStyle().showMinorTicks, isFalse);
    });
  });

  group('spine pinning when the origin is out of view', () {
    // Ticks and tick labels anchor at clamp(map(0)) — the nearest edge
    // when 0 leaves the viewport. The spine must travel with them:
    // previously it vanished (numbers floating without a line), and the
    // pinned side flipped with pan direction.
    const size = Size(400, 400);
    const blackAxis = AxisStyle(color: Color(0xFF000000));

    test('Y spine pins to the left edge when xMin > 0', () async {
      final bytes = await renderAxisLine(
        xAxis: const AxisStyle(showSpine: false),
        yAxis: blackAxis,
        rightYAxis: null,
        viewport: const ViewportSpec(
          xMin: 2,
          xMax: 12,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: true,
        ),
      );
      final left = countDarkPixelsInBand(bytes, size, xMin: 0, xMax: 70);
      final right = countDarkPixelsInBand(bytes, size, xMin: 330, xMax: 400);
      expect(left, greaterThan(0), reason: 'spine must pin to left edge');
      expect(right, equals(0), reason: 'nothing must draw at right edge');
    });

    test('Y spine pins to the right edge when xMax < 0', () async {
      final bytes = await renderAxisLine(
        xAxis: const AxisStyle(showSpine: false),
        yAxis: blackAxis,
        rightYAxis: null,
        viewport: const ViewportSpec(
          xMin: -12,
          xMax: -2,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: true,
        ),
      );
      final left = countDarkPixelsInBand(bytes, size, xMin: 0, xMax: 70);
      final right = countDarkPixelsInBand(bytes, size, xMin: 330, xMax: 400);
      expect(right, greaterThan(0), reason: 'spine must pin to right edge');
      expect(left, equals(0), reason: 'nothing must draw at left edge');
    });

    test('X spine pins to the bottom edge when yMin > 0', () async {
      // World 0 lies below the visible window, so the nearest edge
      // is the bottom.
      final bytes = await renderAxisLine(
        xAxis: blackAxis,
        yAxis: const AxisStyle(showSpine: false),
        rightYAxis: null,
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: 2,
          yMax: 12,
          lockAspectRatio: true,
        ),
      );
      final top = countDarkPixelsInRowBand(bytes, size, yMin: 0, yMax: 70);
      final bottom = countDarkPixelsInRowBand(
        bytes,
        size,
        yMin: 330,
        yMax: 400,
      );
      expect(bottom, greaterThan(0), reason: 'spine must pin to bottom edge');
      expect(top, equals(0), reason: 'nothing must draw at top edge');
    });

    test('X spine pins to the top edge when yMax < 0', () async {
      // World 0 lies above the visible window, so the nearest edge
      // is the top.
      final bytes = await renderAxisLine(
        xAxis: blackAxis,
        yAxis: const AxisStyle(showSpine: false),
        rightYAxis: null,
        viewport: const ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -12,
          yMax: -2,
          lockAspectRatio: true,
        ),
      );
      final top = countDarkPixelsInRowBand(bytes, size, yMin: 0, yMax: 70);
      final bottom = countDarkPixelsInRowBand(
        bytes,
        size,
        yMin: 330,
        yMax: 400,
      );
      expect(top, greaterThan(0), reason: 'spine must pin to top edge');
      expect(bottom, equals(0), reason: 'nothing must draw at bottom edge');
    });

    test('Y spine pins to the edge on a log X scale', () async {
      // mapX(0) on log goes through the log-safe sentinel, so the
      // origin is never "in view" — the spine must still pin instead
      // of vanishing while labels clamp to the edge.
      final bytes = await renderAxisLine(
        xAxis: const AxisStyle(showSpine: false),
        yAxis: blackAxis,
        rightYAxis: null,
        viewport: const ViewportSpec(
          xMin: 1,
          xMax: 100,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: true,
        ),
        scale: const ScaleSpec(xScale: ScaleType.logarithmic),
      );
      final left = countDarkPixelsInBand(bytes, size, xMin: 0, xMax: 70);
      expect(left, greaterThan(0), reason: 'spine must pin on log scale');
    });
  });
}
