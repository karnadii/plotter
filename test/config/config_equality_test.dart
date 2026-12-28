import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/grid_spacing_calculator.dart';
import 'package:plotter/src/core/constants.dart';
import 'package:plotter/src/style/neutral_palette.dart';

/// Config, style, core and series-polish guard tests.
///
/// Each group pins one behavior; a failing group here is the
/// specification for the corresponding change.
void main() {
  group('annotation props completeness', () {
    test('PointAnnotation forwards color and lists it in props', () {
      const a = PointAnnotation(x: 1, y: 2, color: Colors.red);
      const b = PointAnnotation(x: 1, y: 2, color: Colors.blue);
      expect(a.color, Colors.red);
      expect(a, isNot(equals(b)));
      expect(a.props, contains(Colors.red));
    });

    test('TextAnnotation forwards textStyle and lists it', () {
      const style = TextStyle(fontSize: 12);
      const a = TextAnnotation(x: 1, y: 2, text: 't', textStyle: style);
      const b = TextAnnotation(x: 1, y: 2, text: 't');
      expect(a.textStyle, style);
      expect(a, isNot(equals(b)));
      expect(a.props, contains(style));
    });

    test('LatexAnnotation forwards haloColor/haloWidth', () {
      const a = LatexAnnotation(
        x: 1,
        y: 2,
        latex: r'\frac{a}{b}',
        haloColor: Colors.white,
        haloWidth: 3.0,
      );
      const b = LatexAnnotation(x: 1, y: 2, latex: r'\frac{a}{b}');
      expect(a.haloColor, Colors.white);
      expect(a.haloWidth, 3.0);
      expect(a, isNot(equals(b)));
      expect(a.props, contains(Colors.white));
    });

    test('all five subtypes list every stored ctor field in props', () {
      expect(
        const PointAnnotation(
          x: 1,
          y: 2,
          radius: 3,
          label: 'l',
          color: Colors.red,
          labelStyle: TextStyle(),
        ).props.length,
        6,
      );
      expect(
        const VerticalLineAnnotation(
          x: 1,
          label: 'l',
          color: Colors.red,
          lineWidth: 4,
          dashPattern: [2],
          labelStyle: TextStyle(),
        ).props.length,
        6,
      );
      expect(
        const HorizontalLineAnnotation(
          y: 1,
          label: 'l',
          color: Colors.red,
          lineWidth: 4,
          dashPattern: [2],
          labelStyle: TextStyle(),
        ).props.length,
        6,
      );
      expect(
        const TextAnnotation(
          x: 1,
          y: 2,
          text: 't',
          color: Colors.red,
          textStyle: TextStyle(),
        ).props.length,
        7,
      );
      expect(
        const LatexAnnotation(
          x: 1,
          y: 2,
          latex: 'l',
          color: Colors.red,
          haloColor: Colors.white,
          haloWidth: 2,
        ).props.length,
        9,
      );
    });
  });

  group('series-color cache', () {
    test('resolveSeriesColors returns an unmodifiable palette', () {
      final config = ResolvedConfig(
        theme: PlotTheme(seriesColors: const [Colors.red, Colors.blue]),
      );
      final palette = config.resolveSeriesColors(2);
      expect(palette, const [Colors.red, Colors.blue]);
      expect(() => palette.add(Colors.green), throwsUnsupportedError);
    });

    test('palette change with equal-length list invalidates the cache', () {
      final config = ResolvedConfig(
        theme: PlotTheme(seriesColors: const [Colors.red, Colors.blue]),
      );
      expect(config.resolveSeriesColors(2), const [Colors.red, Colors.blue]);
      final updated = config.copyWith(
        theme: PlotTheme(seriesColors: const [Colors.green, Colors.blue]),
      );
      expect(updated.resolveSeriesColors(2), const [Colors.green, Colors.blue]);
    });
  });

  group('scientific formatting of extreme values', () {
    test('subnormal and huge values do not throw', () {
      expect(() => PlotNumberFormatter.format(5e-324), returnsNormally);
      expect(() => PlotNumberFormatter.format(1e-323), returnsNormally);
      expect(() => PlotNumberFormatter.format(1e308), returnsNormally);
      // Extreme subnormal underflows 10^exp to zero: fail-soft
      // engine-style fallback (no throw, exact round-trip string).
      expect(PlotNumberFormatter.format(5e-324), '5e-324');
      expect(PlotNumberFormatter.format(1e-323), '1e-323');
      // Huge but representable values keep the superscript form
      // (int-pow overflow fixed by the 10.0 base above).
      expect(PlotNumberFormatter.format(1e308), '1×10³⁰⁸');
    });

    test('negative zero formats as zero', () {
      expect(PlotNumberFormatter.format(-0.0), '0');
    });
  });

  group('Plot.controller swap and initialPanZoom', () {
    test('PlotController(initialPanZoom:) seeds initial panZoom', () {
      const initial = PanZoom(zoom: 2.5, panX: 1.0, panY: -0.5);
      final controller = PlotController(initialPanZoom: initial);
      addTearDown(controller.dispose);
      expect(controller.panZoom, initial);
    });

    testWidgets('swapping only the controller re-attaches cleanly', (
      tester,
    ) async {
      final first = PlotController();
      Widget build(PlotController c) => MaterialApp(
        home: Plot(
          spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
          controller: c,
        ),
      );
      await tester.pumpWidget(build(first));
      await tester.pump();
      final second = PlotController();
      await tester.pumpWidget(build(second));
      await tester.pump();
      // The new handle drives the plot; the swap itself repainted
      // nothing observable (painters consume ResolvedConfig, never
      // the chrome object).
      expect(() => second.zoomIn(), returnsNormally);
      await tester.pump();
      first.dispose();
      second.dispose();
    });
  });

  group('config asserts fail loud in debug', () {
    test('PlotGrid subtypes reject degenerate geometry', () {
      expect(
        () => PolarGrid(radialLineCount: 0),
        throwsA(isA<AssertionError>()),
      );
      expect(() => DotGrid(dotRadius: -1), throwsA(isA<AssertionError>()));
      expect(() => IsometricGrid(spacing: -1), throwsA(isA<AssertionError>()));
      expect(
        () => IsometricGrid(angle: double.nan),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => IsometricGrid(angle: double.infinity),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => IsometricGrid(angle: double.negativeInfinity),
        throwsA(isA<AssertionError>()),
      );
    });

    test('AxisStyle step stays fail-soft (no assert)', () {
      // Deliberately NOT an assert: paint_nan_guards_test pins that
      // step: 0 renders without throwing. A non-positive step yields
      // non-usable spacing that renderers skip via isUsableSpacing.
      expect(() => AxisStyle(step: 0), returnsNormally);
      expect(() => AxisStyle(step: -2), returnsNormally);
      expect(const AxisStyle(step: 0).step, 0);
    });

    test('DraggablePoint rejects non-positive radius', () {
      expect(
        () => DraggablePoint(xParam: 'a', yParam: 'b', radius: 0),
        throwsA(isA<AssertionError>()),
      );
    });

    test('SecondaryAxisSpec ordering throws in every build mode', () {
      expect(
        () => SecondaryAxisSpec(yMin: 5, yMax: 5),
        throwsA(anyOf(isA<AssertionError>(), isA<ArgumentError>())),
      );
    });
  });

  group('B7/B8 grid-spacing degenerate guards', () {
    test('calculateOptimalSpacing never yields ambiguous zero spacing', () {
      expect(GridSpacingCalculator.calculateOptimalSpacing(0), 1.0);
      expect(GridSpacingCalculator.calculateOptimalSpacing(-5), 1.0);
      expect(GridSpacingCalculator.calculateOptimalSpacing(double.nan), 1.0);
      expect(
        GridSpacingCalculator.calculateOptimalSpacing(double.infinity),
        1.0,
      );
      // Extreme subnormal: 10^exponent underflows to zero, so the
      // result guard maps it to the 1.0 failure sentinel.
      expect(GridSpacingCalculator.calculateOptimalSpacing(5e-323), 1.0);
      // Merely tiny (not underflowed) ranges still run the valid
      // 1/2/5 ladder — the outcome is positive and finite, never an
      // ambiguous zero.
      final tiny = GridSpacingCalculator.calculateOptimalSpacing(1e-320);
      expect(tiny > 0 && tiny.isFinite, isTrue);
    });

    test('log decade spacing rejects non-positive bounds', () {
      expect(GridSpacingCalculator.calculateLogDecadeSpacing(0, 10), 1.0);
      expect(GridSpacingCalculator.calculateLogDecadeSpacing(-3, 10), 1.0);
      expect(GridSpacingCalculator.calculateLogDecadeSpacing(10, 10), 1.0);
    });

    test('minor subdivisions fall back on degenerate input', () {
      expect(GridSpacingCalculator.calculateMinorSubdivisions(0), 4);
      expect(GridSpacingCalculator.calculateMinorSubdivisions(double.nan), 4);
    });
  });

  group('PlotTheme const + legend radius unification', () {
    test('PlotTheme has a const constructor', () {
      const style = PlotTheme();
      expect(style.lineWidth, 2.0);
    });

    test('defaultTextColor follows the legend background', () {
      const light = PlotTheme();
      expect(light.legendTextColor, NeutralPalette.shade950);
      final dark = PlotTheme(
        legend: LegendStyle(backgroundColor: Colors.black),
      );
      expect(dark.legendTextColor, Colors.white);
    });

    test('LegendStyle.hidden uses the shared 8px radius', () {
      expect(LegendStyle.hidden.borderRadius, 8);
      expect(const LegendStyle().borderRadius, 8);
    });
  });

  group('adaptGridToBackground flag', () {
    test('default true preserves current dark visuals', () {
      final config = ResolvedConfig(theme: PlotTheme.dark());
      expect(config.adaptGridToBackground, isTrue);
      expect((config.grid as CartesianGrid).color, NeutralPalette.shade500);
    });

    test('false keeps the caller grid untouched', () {
      final config = ResolvedConfig(
        theme: PlotTheme.dark(),
        adaptGridToBackground: false,
      );
      expect((config.grid as CartesianGrid).color, isNull);
    });

    test('flag participates in copyWith and equality', () {
      final config = ResolvedConfig();
      expect(
        config.copyWith(adaptGridToBackground: false).adaptGridToBackground,
        isFalse,
      );
      expect(
        config,
        isNot(equals(config.copyWith(adaptGridToBackground: false))),
      );
    });
  });

  group('precisionForSpacing', () {
    test('pins the spacing ladder', () {
      expect(PlotNumberFormatter.precisionForSpacing(1), 2);
      expect(PlotNumberFormatter.precisionForSpacing(2), 2);
      expect(PlotNumberFormatter.precisionForSpacing(2.5), 2);
      expect(PlotNumberFormatter.precisionForSpacing(5), 2);
      expect(PlotNumberFormatter.precisionForSpacing(10), 1);
    });

    test('format honors the shared helper', () {
      expect(PlotNumberFormatter.format(1.234, gridSpacing: 5), '1.23');
      expect(PlotNumberFormatter.format(1.26, gridSpacing: 10), '1.3');
    });
  });

  group('O misc polish', () {
    test('dash patterns are canonical const values', () {
      expect(PlotLineStyle.dashed.dashPattern, const [4, 4]);
      expect(PlotLineStyle.dotted.dashPattern, const [1, 2]);
      expect(PlotLineStyle.longDash.dashPattern, const [8, 4]);
      expect(PlotLineStyle.dashDot.dashPattern, const [6, 2, 1, 2]);
      expect(PlotLineStyle.solid.dashPattern, isNull);
      expect(
        identical(
          PlotLineStyle.dashed.dashPattern,
          PlotLineStyle.dashed.dashPattern,
        ),
        isTrue,
      );
    });

    test('responsiveFontSize preserves fractional scale', () {
      // scale = 370/400 = 0.925 (inside the [0.9, 1.8] clamp): the
      // result keeps the fraction instead of rounding to 10.0.
      const rect = Rect.fromLTWH(0, 0, 370, 370);
      expect(PlotConstants.responsiveFontSize(rect, 11), closeTo(10.175, 1e-9));
      expect(PlotConstants.responsiveFontSize(rect, 11), isNot(equals(10.0)));
    });

    test('formatLogDecade renders multi-digit negative exponents', () {
      expect(PlotNumberFormatter.formatLogDecade(-12), '10⁻¹²');
      expect(PlotNumberFormatter.formatLogDecade(3), '10³');
    });

    test('plotSemanticsValue caps long label lists', () {
      const loc = _SemanticsProbe();
      final many = List.generate(12, (i) => 's$i');
      final value = loc.plotSemanticsValue(
        view: 'X from 0 to 1',
        seriesLabels: many,
      );
      expect(value, contains('Showing 12 series'));
      expect(value, isNot(contains('s11')));
    });
  });

  group('per-series copyWith', () {
    test('FunctionSeries', () {
      final s = FunctionSeries(expression: 'x');
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(label: 'n').label, 'n');
      expect(s.copyWith(expressions: const ['y']).expressions, const ['y']);
    });

    test('ParametricSeries', () {
      final s = ParametricSeries(xExpression: 't', yExpression: 't');
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(tMin: '1').tMin, '1');
    });

    test('PolarSeries curve and points forms', () {
      final curve = PolarSeries(rExpression: '1');
      expect(curve.copyWith(), equals(curve));
      expect(curve.copyWith(thetaMin: '1').thetaMin, '1');
      final pts = PolarSeries.points(points: [const Point(1, 2)]);
      expect(pts.copyWith(), equals(pts));
    });

    test('ImplicitSeries', () {
      final s = ImplicitSeries(expression: 'x + y');
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(resolution: 20).resolution, 20);
    });

    test('ContourSeries', () {
      final s = ContourSeries(expression: 'x*y');
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(filled: true).filled, isTrue);
    });

    test('NumberLineSeries', () {
      final s = NumberLineSeries(min: '0');
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(minInclusive: true).minInclusive, isTrue);
    });

    test('ImageSeries', () {
      final s = ImageSeries(center: PlotPoint.at(1, 2), width: 3, height: 4);
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(center: PlotPoint.at(9, 2)).center, PlotPoint.at(9, 2));
    });

    test('SlopeFieldSeries', () {
      final s = SlopeFieldSeries(expression: 'x');
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(resolution: 7).resolution, 7);
    });

    test('BoxPlotSeries', () {
      final s = BoxPlotSeries.fromData(
        entries: [
          (position: 1, values: [1.0, 2.0, 3.0]),
        ],
      );
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(boxWidth: 0.9).boxWidth, 0.9);
    });

    test('HeatmapSeries', () {
      final s = HeatmapSeries(expression: 'x+y');
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(resolution: 8).resolution, 8);
    });

    test('VectorFieldSeries', () {
      final s = VectorFieldSeries(dxExpression: 'x', dyExpression: 'y');
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(resolution: 9).resolution, 9);
    });

    test('VectorSeries', () {
      final s = VectorSeries(
        vectors: [VectorItem.at(x: 0, y: 0, dx: 1, dy: 1)],
      );
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(arrowLength: 3).arrowLength, 3);
    });

    test('PointSeries', () {
      final s = PointSeries(position: PlotPoint('1', '2'));
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(position: PlotPoint('1', '3')).position.y, '3');
    });

    test('DataSeries', () {
      final s = DataSeries(data: const [Offset(1, 2)]);
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(showLines: true).showLines, isTrue);
    });

    test('TextSeries', () {
      final s = TextSeries(text: 'hi', position: PlotPoint('1', '2'));
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(fontSize: 9).fontSize, 9);
    });

    test('BarChartSeries', () {
      final s = BarChartSeries(bars: [BarChartItem(position: 1, length: 2)]);
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(barWidth: 0.5).barWidth, 0.5);
    });

    test('HistogramSeries', () {
      final s = HistogramSeries(
        bins: [HistogramItem(min: 0, max: 1, height: 2)],
      );
      expect(s.copyWith(), equals(s));
      expect(s.copyWith(vertical: false).vertical, isFalse);
    });
  });

  group('baseProps', () {
    test('base series fields compose into every props tail', () {
      final s = FunctionSeries(expression: 'x', label: 'L');
      expect(s.baseProps, [
        s.label,
        s.style,
        s.yAxis,
        s.showInLegend,
        s.id,
        s.visible,
      ]);
      expect(s.props.sublist(s.props.length - 6), orderedEquals(s.baseProps));
      final labelOnly = s.copyWith(label: 'M');
      expect(labelOnly, isNot(equals(s)));
    });
  });

  group('BoxPlot checked construction skips revalidation', () {
    test('fromData agrees with the checked path', () {
      final a = BoxPlotSeries.fromData(
        entries: [
          (position: 1, values: [1.0, 2.0, 3.0, 4.0]),
        ],
      );
      final b = BoxPlotSeries.fromData(
        entries: [
          (position: 1, values: [1.0, 2.0, 3.0, 4.0]),
        ],
      );
      expect(a, equals(b));
    });

    test('raw constructor still fails loud on invalid boxes', () {
      // BoxPlotItem's const asserts catch ordering in debug; the
      // series-level runtime check catches what asserts cannot —
      // non-finite values smuggled into a const item.
      expect(
        () => BoxPlotSeries(
          boxes: const [
            BoxPlotItem(
              position: double.nan,
              min: 1,
              q1: 2,
              median: 3,
              q3: 4,
              max: 5,
            ),
          ],
        ),
        throwsArgumentError,
      );
    });
  });

  group('applyAll returns unmodifiable lists', () {
    test('identity path no longer aliases the caller list', () {
      const t = DataSeriesTransform();
      final source = [const Offset(1, 2)];
      final out = t.applyAll(source);
      expect(out, source);
      expect(() => out.add(const Offset(3, 4)), throwsUnsupportedError);
    });

    test('non-identity path stays unmodifiable', () {
      const t = DataSeriesTransform(translation: Offset(1, 0));
      final out = t.applyAll([const Offset(1, 2)]);
      expect(out, const [Offset(2, 2)]);
      expect(() => out.add(const Offset(3, 4)), throwsUnsupportedError);
    });
  });

  group('P4/verbatim doc drive-bys', () {
    test('PlotInteraction documents 21 fields and 18 flags', () {
      // Pinned indirectly: 18 boolean flags + minZoom/maxZoom + poiVisibility.
      const i = PlotInteraction();
      expect(i.props.length, 21);
    });
  });
}

class _SemanticsProbe extends PlotLocalizations {
  const _SemanticsProbe();

  @override
  String poiKindLabel(PoiKind kind) => 'x';
}
