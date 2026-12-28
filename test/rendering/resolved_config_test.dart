import 'dart:math';
import 'dart:ui' show Canvas, ImageByteFormat, PictureRecorder;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';
import 'package:plotter/src/core/constants.dart';
import 'package:plotter/src/style/neutral_palette.dart';

void main() {
  group('ResolvedConfig', () {
    test('copyWith preserves unchanged fields', () {
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        viewport: const ViewportSpec(
          xMin: -5.0,
          xMax: 5.0,
          yMin: -3.0,
          yMax: 3.0,
        ),
        interaction: const PlotInteraction(
          enablePan: true,
          enableZoom: true,
          minZoom: 0.5,
          maxZoom: 20.0,
          showZoomControls: true,
          showFullscreenButton: true,
        ),
      );

      final copy = config.copyWith();

      expect(copy.viewport.xMin, equals(-5.0));
      expect(copy.viewport.xMax, equals(5.0));
      expect(copy.viewport.yMin, equals(-3.0));
      expect(copy.viewport.yMax, equals(3.0));
      expect(copy.interaction.enablePan, isTrue);
      expect(copy.interaction.enableZoom, isTrue);
      expect(copy.interaction.minZoom, equals(0.5));
      expect(copy.interaction.maxZoom, equals(20.0));
    });

    test('copyWith overrides specified fields', () {
      final config = ResolvedConfig();

      final copy = config.copyWith(
        viewport: const ViewportSpec(
          xMin: -20.0,
          xMax: 20.0,
          yMin: -10.0,
          yMax: 10.0,
        ),
        interaction: const PlotInteraction(
          enablePan: false,
          enableZoom: false,
          minZoom: 0.1,
          maxZoom: 100.0,
        ),
      );

      expect(copy.viewport.xMin, equals(-20.0));
      expect(copy.viewport.xMax, equals(20.0));
      expect(copy.interaction.enablePan, isFalse);
      expect(copy.interaction.enableZoom, isFalse);
      expect(copy.interaction.minZoom, equals(0.1));
      expect(copy.interaction.maxZoom, equals(100.0));
    });

    test('copyWith can clear nullable rightYAxis and annotations', () {
      final base = ResolvedConfig(
        rightYAxis: const SecondaryAxisSpec(yMin: -5, yMax: 5),
        title: 'My Plot',
        annotations: [HorizontalLineAnnotation(y: 0.0)],
      );
      expect(base.rightYAxis, isNotNull);
      expect(base.title, equals('My Plot'));
      expect(base.annotations, hasLength(1));

      final cleared = base.copyWith(
        clearRightYAxis: true,
        clearAnnotations: true,
      );
      expect(cleared.rightYAxis, isNull);
      expect(cleared.annotations, isEmpty);

      final preserved = base.copyWith();
      expect(preserved.rightYAxis, isNotNull);
      expect(preserved.title, equals('My Plot'));
      expect(preserved.annotations, hasLength(1));
    });

    test('style returns provided style', () {
      final style = PlotTheme(lineWidth: 5.0);
      final config = ResolvedConfig(theme: style);
      expect(config.theme.lineWidth, equals(5.0));
    });

    test('style falls back to light theme when omitted', () {
      final config = ResolvedConfig();
      expect(config.theme.lineWidth, equals(2.0));
      expect(config.theme.legend, isNotNull);
    });

    test('style can use dark theme config', () {
      final config = ResolvedConfig(theme: PlotTheme.dark());
      expect(config.theme.axisColor, equals(NeutralPalette.shade200));
    });

    test('effectiveShowZoomControls respects config', () {
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(
          enableZoom: true,
          showZoomControls: true,
        ),
      );
      expect(config.effectiveShowZoomControls, isTrue);

      final noZoomConfig = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(
          enableZoom: false,
          showZoomControls: true,
        ),
      );
      expect(noZoomConfig.effectiveShowZoomControls, isFalse);

      final hiddenConfig = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(
          enableZoom: true,
          showZoomControls: false,
        ),
      );
      expect(hiddenConfig.effectiveShowZoomControls, isFalse);
    });

    test('effectiveShowFullscreenButton respects config', () {
      final config = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(
          enablePan: true,
          enableZoom: false,
          showFullscreenButton: true,
        ),
      );
      expect(config.effectiveShowFullscreenButton, isTrue);

      final noInteractConfig = ResolvedConfig(
        theme: PlotTheme.light(),
        interaction: const PlotInteraction(
          enablePan: false,
          enableZoom: false,
          showFullscreenButton: true,
        ),
      );
      expect(noInteractConfig.effectiveShowFullscreenButton, isFalse);
    });

    test('resolveSeriesColors uses custom lineColors', () {
      final style = PlotTheme(seriesColors: [Colors.purple, Colors.orange]);
      final config = ResolvedConfig(theme: style);

      final colors = config.resolveSeriesColors(2);
      expect(colors[0], equals(Colors.purple));
      expect(colors[1], equals(Colors.orange));
    });

    test('the colors of the theme start again after the last one', () {
      List<Color> colors(List<Color>? palette) =>
          ResolvedConfig(theme: PlotTheme(seriesColors: palette))
              .resolveSeriesColors(3);

      expect(colors([Colors.teal]), everyElement(Colors.teal));
      expect(colors([Colors.teal, Colors.pink]), [
        Colors.teal,
        Colors.pink,
        Colors.teal,
      ]);
      expect(colors(const []), colors(null));
    });

    test('copyWith(style:) invalidates the color cache', () {
      final config = ResolvedConfig(
        theme: PlotTheme(seriesColors: [Colors.purple, Colors.orange]),
      );
      expect(config.resolveSeriesColors(2)[0], equals(Colors.purple));

      final swapped = config.copyWith(
        theme: PlotTheme(seriesColors: [Colors.red, Colors.blue]),
      );
      expect(swapped.resolveSeriesColors(2)[0], equals(Colors.red));
      expect(swapped.resolveSeriesColors(2)[1], equals(Colors.blue));
    });

    test('copyWith without style preserves the cached colors', () {
      final config = ResolvedConfig(
        theme: PlotTheme(seriesColors: [Colors.purple, Colors.orange]),
      );
      config.resolveSeriesColors(2);

      final unchanged = config.copyWith(
        viewport: const ViewportSpec(xMin: -20, xMax: 20, yMin: -10, yMax: 10),
      );
      expect(unchanged.resolveSeriesColors(2)[0], equals(Colors.purple));
    });

    test('Equatable equality works for ResolvedConfig', () {
      final a = ResolvedConfig();
      final b = ResolvedConfig();
      final c = ResolvedConfig(
        viewport: const ViewportSpec(
          xMin: -5.0,
          xMax: 10.0,
          yMin: -10.0,
          yMax: 10.0,
        ),
      );

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('Equatable equality works for PanZoom', () {
      expect(const PanZoom(), equals(const PanZoom()));
      expect(const PanZoom(), isNot(equals(const PanZoom(zoom: 2.0))));
    });

    test('PanZoom.copyWith overrides specified fields', () {
      final state = const PanZoom();
      final copy = state.copyWith(zoom: 3.0, panX: 5.0);

      expect(copy.zoom, equals(3.0));
      expect(copy.panX, equals(5.0));
      expect(copy.panY, equals(0.0));
    });
  });

  group('PlotTheme', () {
    test('copyWith preserves unchanged fields', () {
      final style = PlotTheme(lineWidth: 3.0);

      final copy = style.copyWith(lineWidth: 5.0);

      expect(copy.lineWidth, equals(5.0));
    });

    test('copyWith overrides multiple fields', () {
      final style = PlotTheme.light();
      final copy = style.copyWith(
        axisColor: Colors.amber,
        legend: style.legend.copyWith(opacity: 0.5),
      );

      expect(copy.axisColor, equals(Colors.amber));
      expect(copy.legend.opacity, equals(0.5));
    });

    test('light factory creates expected style', () {
      final style = PlotTheme.light();
      expect(style.axisColor, equals(NeutralPalette.shade800));
      expect(style.legend.backgroundColor, equals(Colors.white));
    });

    test('dark factory creates expected style', () {
      final style = PlotTheme.dark();
      expect(style.legend.backgroundColor, equals(NeutralPalette.shade900));
    });

    test('new style fields have defaults', () {
      final style = PlotTheme();
      expect(style.crosshair.color, isNotNull);
      expect(style.annotationColor, isNotNull);
      expect(style.selection.fillColor, isNotNull);
      expect(style.selection.borderColor, isNotNull);

      expect(style.controlDock, isNotNull);
      expect(style.helpOverlay, isNotNull);

      expect(style.controlDock.backgroundColor, equals(Colors.white));
      expect(style.helpOverlay.barrierColor, isNotNull);
    });

    test('Equatable equality works for PlotTheme', () {
      final a = PlotTheme(axisColor: Colors.red);
      final b = PlotTheme(axisColor: Colors.red);
      final c = PlotTheme(axisColor: Colors.blue);

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test(
      'defaultTextColor picks black on light backgrounds and white on dark',
      () {
        final light = PlotTheme.light();
        final dark = PlotTheme.dark();

        // White background has high luminance, so text should be dark.
        expect(light.legendTextColor, equals(NeutralPalette.shade950));
        // Dark background has low luminance, so text should be white.
        expect(dark.legendTextColor, equals(Colors.white));
      },
    );

    test('defaultTextColor is recomputed after copyWith with new legend', () {
      final light = PlotTheme.light();
      // Replacing the legend with a dark background should flip the
      // cached text color (because the cache lives on the new instance).
      final swapped = light.copyWith(
        legend: light.legend.copyWith(backgroundColor: Colors.black),
      );
      expect(swapped.legendTextColor, equals(Colors.white));
      // The original instance's cache is unchanged.
      expect(light.legendTextColor, equals(NeutralPalette.shade950));
    });

    test('title inherits axisColor when titleStyle has no color', () async {
      // Same bug class as the right-axis label fixes: when
      // PlotTheme.titleStyle is set without a color, the title
      // rendered in framework-default black instead of axisColor.
      const axisColor = Color(0xFFFF0000);
      final config = ResolvedConfig(
        theme: PlotTheme.light().copyWith(
          axisColor: axisColor,
          titleStyle: const TextStyle(fontSize: 20),
        ),
        title: 'Test Title',
        grid: PlotGrid.none,
        xAxis: AxisStyle.hidden,
        yAxis: AxisStyle.hidden,
      );
      const size = Size(400, 300);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      // The title lives in the chrome layer since the repaint split.
      ChromePlotPainter(config: config).paint(canvas, size);

      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      addTearDown(image.dispose);
      final byteData = await image.toByteData(format: ImageByteFormat.rawRgba);
      final bytes = byteData!.buffer.asUint8List();

      // Title is centered horizontally at y≈6..26 (fontSize 20).
      // Sample the top band for red pixels.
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
        hasRedInRegion(50, 350, 0, 30),
        isTrue,
        reason:
            'plot title must render in axisColor (red) even when '
            'titleStyle has no color',
      );
    });
  });

  group('PlotNumberFormatter', () {
    test('format without gridSpacing uses value magnitude', () {
      expect(PlotNumberFormatter.format(1500.0), equals('1500'));
      expect(PlotNumberFormatter.format(15.0), equals('15'));
      expect(PlotNumberFormatter.format(3.14159), equals('3.14'));
      expect(PlotNumberFormatter.format(0.123), equals('0.123'));
    });

    test('format with gridSpacing uses spacing granularity', () {
      expect(
        PlotNumberFormatter.format(250.0, gridSpacing: 100.0),
        equals('250'),
      );
      expect(
        PlotNumberFormatter.format(15.5, gridSpacing: 10.0),
        equals('15.5'),
      );
      expect(
        PlotNumberFormatter.format(3.141, gridSpacing: 1.0),
        equals('3.14'),
      );
      expect(PlotNumberFormatter.format(0.5, gridSpacing: 0.1), equals('0.5'));
    });

    test('format removes trailing zeros', () {
      expect(PlotNumberFormatter.format(2.0), equals('2'));
      expect(PlotNumberFormatter.format(2.5), equals('2.5'));
      expect(PlotNumberFormatter.format(2.50), equals('2.5'));
    });

    test('format handles zero', () {
      expect(PlotNumberFormatter.format(0.0), equals('0'));
    });

    test('format handles negative values', () {
      expect(PlotNumberFormatter.format(-3.14), equals('-3.14'));
      expect(PlotNumberFormatter.format(-10.0), equals('-10'));
    });
  });

  group('Series Types', () {
    test('FunctionSeries equatable works', () {
      final a = FunctionSeries(expression: 'sin(x)');
      final b = FunctionSeries(expression: 'sin(x)');
      final c = FunctionSeries(expression: 'cos(x)');

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('ParametricSeries equatable works', () {
      final a = ParametricSeries(xExpression: 'cos(t)', yExpression: 'sin(t)');
      final b = ParametricSeries(xExpression: 'cos(t)', yExpression: 'sin(t)');

      expect(a, equals(b));
    });

    test('Annotation types equatable works', () {
      expect(
        VerticalLineAnnotation(x: 5),
        equals(VerticalLineAnnotation(x: 5)),
      );
      expect(
        HorizontalLineAnnotation(y: 3),
        equals(HorizontalLineAnnotation(y: 3)),
      );
      expect(PointAnnotation(x: 1, y: 2), equals(PointAnnotation(x: 1, y: 2)));
      expect(
        TextAnnotation(x: 0, y: 0, text: 'hi'),
        equals(TextAnnotation(x: 0, y: 0, text: 'hi')),
      );
    });

    test('SecondaryAxisSpec equatable works', () {
      final a = SecondaryAxisSpec(
        yMin: 0,
        yMax: 100,
        style: AxisStyle(title: 'Temp'),
      );
      final b = SecondaryAxisSpec(
        yMin: 0,
        yMax: 100,
        style: AxisStyle(title: 'Temp'),
      );
      final c = SecondaryAxisSpec(
        yMin: 0,
        yMax: 50,
        style: AxisStyle(title: 'Temp'),
      );

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('SeriesStyle equatable works', () {
      final a = SeriesStyle(color: Colors.red, lineWidth: 2.0);
      final b = SeriesStyle(color: Colors.red, lineWidth: 2.0);
      final c = SeriesStyle(color: Colors.blue, lineWidth: 2.0);

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('PlotAreaFill equatable works', () {
      final a = PlotAreaFill(baseline: 0.0);
      final b = PlotAreaFill(baseline: 0.0);
      final c = PlotAreaFill(baseline: 1.0);

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('PlotAreaFill defaults to baseline 0 and 0.3 fill opacity', () {
      final a = PlotAreaFill();
      expect(a.baseline, 0.0);
      expect(a.fillOpacity, 0.3);
      expect(a.fillColor, isNull);
    });

    test('PlotAreaFill can override baseline and fillColor', () {
      final a = PlotAreaFill(
        baseline: 1.0,
        fillColor: Colors.amber,
        fillOpacity: 0.5,
      );
      expect(a.baseline, 1.0);
      expect(a.fillColor, Colors.amber);
      expect(a.fillOpacity, 0.5);
    });

    test('SeriesStyle copyWith preserves untouched fields', () {
      const base = SeriesStyle(
        color: Colors.red,
        lineWidth: 2.0,
        pointRadius: 4.0,
      );
      final updated = base.copyWith(lineWidth: 3.0);
      expect(updated.color, base.color);
      expect(updated.lineWidth, 3.0);
      expect(updated.pointRadius, base.pointRadius);
    });

    test('SeriesStyle copyWith can clear nullable fields via clear* flags', () {
      const base = SeriesStyle(
        color: Colors.red,
        lineWidth: 2.0,
        pointShape: PointShape.circle,
        pointRadius: 4.0,
        opacity: 0.8,
      );
      final cleared = base.copyWith(
        clearColor: true,
        clearLineWidth: true,
        clearPointShape: true,
        clearPointRadius: true,
        clearOpacity: true,
      );
      expect(cleared.color, isNull);
      expect(cleared.lineWidth, isNull);
      expect(cleared.pointShape, isNull);
      expect(cleared.pointRadius, isNull);
      expect(cleared.opacity, isNull);
    });

    test('SeriesStyle copyWith omits round-trips equal to the base', () {
      const base = SeriesStyle();
      final same = base.copyWith();
      expect(same, equals(base));
    });
  });

  group('PlotGrid', () {
    test('CartesianGrid defaults are correct', () {
      const config = CartesianGrid();
      expect(config.showMinor, isTrue);
      expect(config.minorSubdivisions, isNull);
      expect(config.color, isNull);
      expect(config.lineWidth, equals(1.0));
    });

    test('PolarGrid defaults and copyWith work', () {
      const config = PolarGrid();
      expect(config.radialLineCount, equals(12));
      expect(config.concentricSubdivisions, isNull);
      expect(config.radialSubdivisions, equals(2));
      expect(config.showMinorConcentric, isNull);
      expect(config.showMinorRadial, isTrue);
      expect(config.showRadiusLabels, isTrue);

      final copy = config.copyWith(
        showMinor: true,
        radialLineCount: 8,
        concentricSubdivisions: 3,
        radialSubdivisions: 2,
        showMinorConcentric: true,
        showMinorRadial: false,
        showRadiusLabels: false,
      );
      expect(copy.showMinor, isTrue);
      expect(copy.radialLineCount, equals(8));
      expect(copy.concentricSubdivisions, equals(3));
      expect(copy.radialSubdivisions, equals(2));
      expect(copy.showMinorConcentric, isTrue);
      expect(copy.showMinorRadial, isFalse);
      expect(copy.showRadiusLabels, isFalse);
    });

    test('Equatable equality works', () {
      const a = CartesianGrid();
      const b = CartesianGrid();
      const c = PlotGrid.none;
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('Equatable equality distinguishes polar-specific fields', () {
      const a = PolarGrid(showMinorRadial: false);
      const b = PolarGrid(showMinorRadial: true);
      expect(a, isNot(equals(b)));
    });

    test('PolarGrid accepts polar-specific controls', () {
      const config = PolarGrid(
        radialLineCount: 8,
        concentricSubdivisions: 5,
        radialSubdivisions: 2,
        showMinorConcentric: true,
        showMinorRadial: true,
        showRadiusLabels: false,
      );
      expect(config.radialLineCount, equals(8));
      expect(config.concentricSubdivisions, equals(5));
      expect(config.radialSubdivisions, equals(2));
      expect(config.showMinorConcentric, isTrue);
      expect(config.showMinorRadial, isTrue);
      expect(config.showRadiusLabels, isFalse);
    });

    test('polar minor controls fall back to general minor settings', () {
      const config = PolarGrid(showMinor: false);
      expect(config.showMinorConcentric, isNull);
      expect(config.showMinorRadial, isTrue);
    });
  });

  group('AxisStyle', () {
    test('defaults are correct', () {
      const config = AxisStyle();
      expect(config.showSpine, isTrue);
      expect(config.showTickLabels, isTrue);
      expect(config.arrows, equals(ArrowDirection.none));
      expect(config.step, isNull);
      expect(config.title, isNull);
    });

    test('copyWith overrides fields', () {
      const config = AxisStyle();
      final copy = config.copyWith(
        showSpine: false,
        arrows: ArrowDirection.both,
        title: 'Time (s)',
        step: 2.0,
      );
      expect(copy.showSpine, isFalse);
      expect(copy.arrows, equals(ArrowDirection.both));
      expect(copy.title, equals('Time (s)'));
      expect(copy.step, equals(2.0));
      expect(copy.showTickLabels, isTrue);
    });

    test('Equatable equality works', () {
      const a = AxisStyle();
      const b = AxisStyle();
      const c = AxisStyle(showSpine: false);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('Series edge cases', () {
    test('PolarSeries with explicit points stores them', () {
      final pts = [const Point(1.0, 0.0), const Point(0.0, 1.0)];
      final s = PolarSeries.points(points: pts);
      expect(s.points, same(pts));
      expect(s.rExpressions, isNull);
    });

    test('PolarSeries curve form with empty rExpressions asserts', () {
      expect(
        () => PolarSeries.family(rExpressions: const []),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('ResolvedConfig.resolveSeriesColors palette fallback', () {
    test('wraps around defaultColorPalette when count > palette length', () {
      // With no lineColors, every index uses the default palette,
      // wrapping past the end. lineColor is no longer consulted.
      final config = ResolvedConfig(theme: PlotTheme.light());
      final colors = config.resolveSeriesColors(
        PlotConstants.defaultColorPalette.length + 2,
      );
      expect(colors, hasLength(PlotConstants.defaultColorPalette.length + 2));
      // index 0 → palette[0]
      expect(colors[0], PlotConstants.defaultColorPalette.first);
      // index 1 → palette[1]
      expect(colors[1], PlotConstants.defaultColorPalette[1]);
      // index palette.length → palette[0] (wrap-around)
      expect(
        colors[PlotConstants.defaultColorPalette.length],
        PlotConstants.defaultColorPalette.first,
      );
    });

    test(
      'uses default palette when no lineColors are configured (single series)',
      () {
        final config = ResolvedConfig(theme: PlotTheme.light());
        final colors = config.resolveSeriesColors(1);
        expect(colors, [PlotConstants.defaultColorPalette.first]);
      },
    );

    test('resolveSeriesColors caches results per count', () {
      // The cache moved into ResolvedConfig itself; same style
      // returns the same List instance for the same count.
      final config = ResolvedConfig(theme: PlotTheme.light());
      final first = config.resolveSeriesColors(3);
      final second = config.resolveSeriesColors(3);
      expect(identical(first, second), isTrue);
    });

    test('resolveSeriesColors invalidates cache on style change', () {
      // copyWith with a new style produces a fresh cache.
      final original = ResolvedConfig(
        theme: PlotTheme.light().copyWith(seriesColors: const [Colors.red]),
      );
      final swapped = original.copyWith(
        theme: PlotTheme.light().copyWith(seriesColors: const [Colors.blue]),
      );
      original.resolveSeriesColors(3);
      swapped.resolveSeriesColors(3);
      final firstRed = original.resolveSeriesColors(3);
      final firstBlue = swapped.resolveSeriesColors(3);
      // Different palettes per style → the cached List instances
      // must differ.
      expect(identical(firstRed, firstBlue), isFalse);
      expect(firstRed.first, Colors.red);
      expect(firstBlue.first, Colors.blue);
    });
  });

  group('Config copyWith clearing', () {
    test('SecondaryAxisSpec.copyWith preserves and updates style', () {
      const base = SecondaryAxisSpec(
        yMin: 0,
        yMax: 1,
        style: AxisStyle(title: 'orig'),
      );
      final cleared = base.copyWith(
        style: base.style.copyWith(clearTitle: true),
      );
      expect(cleared.style.title, isNull);
      expect(cleared.yMin, base.yMin);
      expect(cleared.yMax, base.yMax);
    });

    test('SecondaryAxisSpec.copyWith omits preserve fields', () {
      const base = SecondaryAxisSpec(
        yMin: 0,
        yMax: 1,
        style: AxisStyle(
          title: 'L',
          color: Colors.red,
          titleStyle: TextStyle(fontSize: 12),
          showTickLabels: true,
        ),
      );
      final same = base.copyWith();
      expect(same, equals(base));
    });

    test('LegendStyle.copyWith(textStyle: null) clears textStyle', () {
      const base = LegendStyle(textStyle: TextStyle(fontSize: 12));
      final cleared = base.copyWith(clearTextStyle: true);
      expect(cleared.textStyle, isNull);
    });

    test('PolarGrid.copyWith clears minor grid fields', () {
      const base = PolarGrid(
        showMinor: true,
        minorSubdivisions: 5,
        minorColor: Colors.red,
        minorLineWidth: 1.0,
        showSubMinor: true,
        subMinorColor: Colors.green,
        subMinorLineWidth: 0.5,
        concentricSubdivisions: 3,
        radialSubdivisions: 4,
        showMinorConcentric: true,
        showMinorRadial: true,
      );
      final cleared = base.copyWith(
        clearMinorSubdivisions: true,
        clearMinorColor: true,
        clearSubMinorColor: true,
        clearConcentricSubdivisions: true,
        clearShowMinorConcentric: true,
      );
      expect(cleared.minorSubdivisions, isNull);
      expect(cleared.minorColor, isNull);
      expect(cleared.subMinorColor, isNull);
      expect(cleared.concentricSubdivisions, isNull);
      expect(cleared.showMinorConcentric, isNull);
      // non-nullable fields preserved
      expect(cleared.minorLineWidth, base.minorLineWidth);
      expect(cleared.subMinorLineWidth, base.subMinorLineWidth);
    });

    test('AxisStyle.copyWith can clear step via clearStep', () {
      const base = AxisStyle(step: 0.5);
      final cleared = base.copyWith(clearStep: true);
      expect(cleared.step, isNull);
    });

    test('PlotInteraction.copyWith no-op round-trips', () {
      const base = PlotInteraction();
      final same = base.copyWith();
      expect(same, equals(base));
    });
  });

  group('PanZoom NaN-zoom fallback', () {
    test('NaN zoom is replaced with 1.0', () {
      const base = PanZoom(zoom: 2.0);
      final patched = base.copyWith(zoom: double.nan);
      expect(patched.zoom, 1.0);
    });

    test('zero zoom is replaced with 1.0', () {
      const base = PanZoom(zoom: 2.0);
      final patched = base.copyWith(zoom: 0.0);
      expect(patched.zoom, 1.0);
    });

    test('negative zoom is replaced with 1.0', () {
      const base = PanZoom(zoom: 2.0);
      final patched = base.copyWith(zoom: -3.0);
      expect(patched.zoom, 1.0);
    });
  });
}
