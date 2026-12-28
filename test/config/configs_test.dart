import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/style/neutral_palette.dart';

void main() {
  group('ViewportSpec', () {
    test('default constructor creates square viewport', () {
      const vp = ViewportSpec();
      expect(vp.xMin, equals(-10.0));
      expect(vp.xMax, equals(10.0));
      expect(vp.yMin, equals(-10.0));
      expect(vp.yMax, equals(10.0));
    });

    test('positional constructor sets custom bounds', () {
      const vp = ViewportSpec(xMin: 0.0, xMax: 100.0, yMin: -50.0, yMax: 50.0);
      expect(vp.xMin, equals(0.0));
      expect(vp.xMax, equals(100.0));
      expect(vp.yMin, equals(-50.0));
      expect(vp.yMax, equals(50.0));
    });

    test('asserts xMin < xMax', () {
      expect(
        () => ViewportSpec(xMin: 10.0, xMax: 5.0, yMin: 0.0, yMax: 10.0),
        throwsA(isA<AssertionError>()),
      );
    });

    test('asserts yMin < yMax', () {
      expect(
        () => ViewportSpec(xMin: 0.0, xMax: 10.0, yMin: 5.0, yMax: 0.0),
        throwsA(isA<AssertionError>()),
      );
    });

    test('square factory creates symmetric viewport', () {
      final vp = ViewportSpec.square(5.0);
      expect(vp.xMin, equals(-5.0));
      expect(vp.xMax, equals(5.0));
      expect(vp.yMin, equals(-5.0));
      expect(vp.yMax, equals(5.0));
    });

    test('copyWith overrides specified fields', () {
      const vp = ViewportSpec(xMin: -5.0, xMax: 5.0, yMin: -3.0, yMax: 3.0);
      final copy = vp.copyWith(xMin: -10.0, yMax: 8.0);
      expect(copy.xMin, equals(-10.0));
      expect(copy.xMax, equals(5.0));
      expect(copy.yMin, equals(-3.0));
      expect(copy.yMax, equals(8.0));
    });

    test('Equatable equality works', () {
      const a = ViewportSpec();
      const b = ViewportSpec();
      const c = ViewportSpec(xMin: -5.0, xMax: 5.0, yMin: -5.0, yMax: 5.0);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('PlotInteraction', () {
    test('defaults enable all interactions', () {
      const i = PlotInteraction();
      expect(i.enablePan, isTrue);
      expect(i.enableZoom, isTrue);
      expect(i.enableZoomToRect, isTrue);
      expect(i.enableKeyboard, isTrue);
      expect(i.enableCrosshair, isTrue);
      expect(i.enableSnapToCurve, isTrue);
      expect(i.enableSnapToGrid, isFalse);
      expect(i.enableScrollZoom, isTrue);
      expect(i.minZoom, equals(0.1));
      expect(i.maxZoom, equals(50.0));
      // Point-of-interest visibility mode defaults to onSelected.
      expect(i.poiVisibility, equals(PoiVisibility.onSelected));
    });

    test('asserts minZoom > 0', () {
      expect(
        () => PlotInteraction(minZoom: 0.0),
        throwsA(isA<AssertionError>()),
      );
    });

    test('asserts minZoom <= maxZoom', () {
      expect(
        () => PlotInteraction(minZoom: 10.0, maxZoom: 5.0),
        throwsA(isA<AssertionError>()),
      );
    });

    test('none static disables everything', () {
      const i = PlotInteraction.none;
      expect(i.enablePan, isFalse);
      expect(i.enableZoom, isFalse);
      expect(i.enableZoomToRect, isFalse);
      expect(i.enableKeyboard, isFalse);
      expect(i.enableCrosshair, isFalse);
      expect(i.enableSnapToCurve, isFalse);
      expect(i.enableScrollZoom, isFalse);
    });

    test('copyWith overrides specified fields', () {
      const i = PlotInteraction();
      final copy = i.copyWith(enablePan: false, minZoom: 0.5, maxZoom: 25.0);
      expect(copy.enablePan, isFalse);
      expect(copy.enableZoom, isTrue);
      expect(copy.minZoom, equals(0.5));
      expect(copy.maxZoom, equals(25.0));
    });

    test('Equatable equality works', () {
      const a = PlotInteraction();
      const b = PlotInteraction();
      const c = PlotInteraction(enablePan: false);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('showFitButton defaults true, none disables it', () {
      expect(const PlotInteraction().showFitButton, isTrue);
      expect(PlotInteraction.none.showFitButton, isFalse);
      expect(
        const PlotInteraction().copyWith(showFitButton: false).showFitButton,
        isFalse,
      );
      expect(
        const PlotInteraction(showFitButton: false),
        isNot(equals(const PlotInteraction())),
      );
    });
  });

  group('ScaleSpec', () {
    test('defaults are linear numerical', () {
      const s = ScaleSpec();
      expect(s.xScale, equals(ScaleType.linear));
      expect(s.yScale, equals(ScaleType.linear));
      expect(s.xAxisType, equals(AxisType.numerical));
      expect(s.yAxisType, equals(AxisType.numerical));
    });

    test('static logX sets xScale to logarithmic', () {
      const s = ScaleSpec.logX;
      expect(s.xScale, equals(ScaleType.logarithmic));
      expect(s.yScale, equals(ScaleType.linear));
    });

    test('static logY sets yScale to logarithmic', () {
      const s = ScaleSpec.logY;
      expect(s.xScale, equals(ScaleType.linear));
      expect(s.yScale, equals(ScaleType.logarithmic));
    });

    test('static logLog sets both axes to logarithmic', () {
      const s = ScaleSpec.logLog;
      expect(s.xScale, equals(ScaleType.logarithmic));
      expect(s.yScale, equals(ScaleType.logarithmic));
    });

    test('static dateTime sets xAxisType to dateTime', () {
      const s = ScaleSpec.dateTimeX;
      expect(s.xAxisType, equals(AxisType.dateTime));
      expect(s.yAxisType, equals(AxisType.numerical));
    });

    test('static dateTimeY sets yAxisType to dateTime', () {
      const s = ScaleSpec.dateTimeY;
      expect(s.xAxisType, equals(AxisType.numerical));
      expect(s.yAxisType, equals(AxisType.dateTime));
    });

    test('copyWith overrides fields', () {
      const s = ScaleSpec();
      final copy = s.copyWith(
        xScale: ScaleType.logarithmic,
        xAxisType: AxisType.dateTime,
      );
      expect(copy.xScale, equals(ScaleType.logarithmic));
      expect(copy.yScale, equals(ScaleType.linear));
      expect(copy.xAxisType, equals(AxisType.dateTime));
    });

    test('Equatable equality works', () {
      const a = ScaleSpec();
      const b = ScaleSpec();
      const c = ScaleSpec.logX;
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('SecondaryAxisSpec', () {
    test('constructor sets all fields', () {
      const config = SecondaryAxisSpec(
        yMin: 0.0,
        yMax: 100.0,
        style: AxisStyle(
          title: 'Temperature',
          color: Colors.red,
          showTickLabels: false,
        ),
      );
      expect(config.yMin, equals(0.0));
      expect(config.yMax, equals(100.0));
      expect(config.style.title, equals('Temperature'));
      expect(config.style.color, equals(Colors.red));
      expect(config.style.showTickLabels, isFalse);
    });

    test('asserts yMin < yMax', () {
      expect(
        () => SecondaryAxisSpec(yMin: 100.0, yMax: 0.0),
        throwsA(isA<AssertionError>()),
      );
    });

    test('Equatable equality works', () {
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
  });

  group('LegendStyle', () {
    test('defaults enable the legend', () {
      const s = LegendStyle();
      expect(s.showLegend, isTrue);
      expect(s.backgroundColor, equals(Colors.white));
      expect(s.opacity, equals(0.96));
    });

    test('hidden disables the legend', () {
      const s = LegendStyle.hidden;
      expect(s.showLegend, isFalse);
    });

    test('copyWith overrides fields', () {
      const s = LegendStyle();
      final copy = s.copyWith(showLegend: false, opacity: 0.5);
      expect(copy.showLegend, isFalse);
      expect(copy.opacity, equals(0.5));
    });

    test('copyWith handles nullable TextStyle fields', () {
      const s = LegendStyle();
      final textStyle = TextStyle(fontSize: 14.0);
      final copy = s.copyWith(textStyle: textStyle);
      expect(copy.textStyle, equals(textStyle));
    });

    test('copyWith clears nullable fields when clearTextStyle is true', () {
      const s = LegendStyle(textStyle: TextStyle(fontSize: 12.0));
      final copy = s.copyWith(clearTextStyle: true);
      expect(copy.textStyle, isNull);
    });

    test('Equatable equality works', () {
      const a = LegendStyle();
      const b = LegendStyle();
      const c = LegendStyle(opacity: 0.4);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('CoordinateReadoutStyle', () {
    test('defaults enable the readout and anchor it bottom-left', () {
      const s = CoordinateReadoutStyle();
      expect(s.showReadout, isTrue);
      expect(
        s.padding,
        equals(const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
      );
      expect(
        s.position,
        const PlotOverlayPosition.anchored(alignment: Alignment.bottomLeft),
      );
    });

    test('copyWith overrides fields', () {
      const s = CoordinateReadoutStyle();
      final copy = s.copyWith(
        showReadout: false,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      );
      expect(copy.showReadout, isFalse);
      expect(
        copy.padding,
        equals(const EdgeInsets.symmetric(horizontal: 20, vertical: 6)),
      );
    });

    test('Equatable equality works', () {
      const a = CoordinateReadoutStyle();
      const b = CoordinateReadoutStyle();
      const c = CoordinateReadoutStyle(showReadout: false);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('CrosshairStyle', () {
    test('defaults have reasonable values', () {
      const s = CrosshairStyle();
      expect(s.color, equals(const Color(0x9E9E9E9E)));
      expect(s.snapStrokeColor, equals(Colors.white));
      expect(s.dashPattern, isNull);
    });

    test('constructor sets all fields', () {
      const dash = [5.0, 3.0];
      const s = CrosshairStyle(
        color: Colors.red,
        snapStrokeColor: Colors.black,
        dashPattern: dash,
      );
      expect(s.color, equals(Colors.red));
      expect(s.snapStrokeColor, equals(Colors.black));
      expect(s.dashPattern, equals(dash));
    });

    test('copyWith overrides fields', () {
      const s = CrosshairStyle();
      final copy = s.copyWith(color: Colors.blue);
      expect(copy.color, equals(Colors.blue));
      expect(copy.snapStrokeColor, equals(Colors.white));
    });

    test('copyWith clears dashPattern when clearDashPattern is true', () {
      const s = CrosshairStyle(dashPattern: [5.0, 3.0]);
      final copy = s.copyWith(clearDashPattern: true);
      expect(copy.dashPattern, isNull);
    });

    test('Equatable equality works', () {
      const a = CrosshairStyle();
      const b = CrosshairStyle();
      const c = CrosshairStyle(color: Colors.red);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('PlotSelectionStyle', () {
    test('defaults have reasonable values', () {
      const s = PlotSelectionStyle();
      expect(s.fillColor, equals(const Color(0x1A000000)));
      expect(s.borderColor, equals(const Color(0xFF71717A)));
    });

    test('copyWith overrides fields', () {
      const s = PlotSelectionStyle();
      final copy = s.copyWith(fillColor: Colors.blue);
      expect(copy.fillColor, equals(Colors.blue));
      expect(copy.borderColor, equals(const Color(0xFF71717A)));
    });

    test('Equatable equality works', () {
      const a = PlotSelectionStyle();
      const b = PlotSelectionStyle();
      const c = PlotSelectionStyle(fillColor: Colors.red);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('ControlDockStyle', () {
    test('defaults have reasonable values', () {
      const s = ControlDockStyle();
      expect(s.backgroundColor, equals(Colors.white));
      expect(s.borderColor, equals(NeutralPalette.shade200));
      expect(s.iconColor, equals(NeutralPalette.shade900));
      expect(s.disabledIconColor, equals(NeutralPalette.shade400));
    });

    test('copyWith overrides fields', () {
      const s = ControlDockStyle();
      final copy = s.copyWith(iconColor: Colors.red);
      expect(copy.iconColor, equals(Colors.red));
      expect(copy.backgroundColor, equals(Colors.white));
    });

    test('Equatable equality works', () {
      const a = ControlDockStyle();
      const b = ControlDockStyle();
      const c = ControlDockStyle(iconColor: Colors.red);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('opacity defaults to 1 and participates in equality', () {
      const a = ControlDockStyle();
      expect(a.opacity, 1.0);
      const b = ControlDockStyle(opacity: 0.5);
      expect(a, isNot(equals(b)));
      expect(a.copyWith(opacity: 0.5), equals(b));
    });
  });

  group('HelpOverlayStyle', () {
    test('defaults have reasonable values', () {
      const s = HelpOverlayStyle();
      expect(s.backgroundColor, equals(Colors.white));
      expect(s.borderColor, equals(NeutralPalette.shade200));
      expect(s.textColor, equals(NeutralPalette.shade950));
      expect(s.keyCapBackgroundColor, equals(NeutralPalette.shade100));
    });

    test('copyWith overrides fields', () {
      const s = HelpOverlayStyle();
      final copy = s.copyWith(textColor: Colors.red);
      expect(copy.textColor, equals(Colors.red));
      expect(copy.backgroundColor, equals(Colors.white));
    });

    test('Equatable equality works', () {
      const a = HelpOverlayStyle();
      const b = HelpOverlayStyle();
      const c = HelpOverlayStyle(textColor: Colors.red);
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });

  group('PlotTheme.themed', () {
    test('creates style from ThemeData', () {
      final theme = ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
      );
      final style = PlotTheme.fromThemeData(theme);
      expect(style.axisColor, isNotNull);
      expect(style.crosshair.color, isNotNull);
      expect(style.backgroundColor, isNotNull);
      expect(style.coordinateReadout.labelStyle, isNotNull);
      expect(style.coordinateReadout.valueStyle, isNotNull);
    });

    test('dark theme produces dark surface', () {
      final theme = ThemeData.dark();
      final style = PlotTheme.fromThemeData(theme);
      expect(style.backgroundColor.computeLuminance(), lessThan(0.5));
    });

    test('light theme produces light surface', () {
      final theme = ThemeData.light();
      final style = PlotTheme.fromThemeData(theme);
      expect(style.backgroundColor.computeLuminance(), greaterThan(0.5));
    });
  });

  group('PlotTheme.light / PlotTheme.dark', () {
    test('light produces vibrant defaults on white surface', () {
      final style = PlotTheme.light();
      expect(style.backgroundColor, equals(Colors.white));
      expect(
        style.coordinateReadout.valueStyle?.color,
        equals(NeutralPalette.shade950),
      );
      expect(style.legend.borderColor, equals(NeutralPalette.shade200));
    });

    test('dark produces vibrant defaults on neutral dark surface', () {
      final style = PlotTheme.dark();
      expect(style.backgroundColor, equals(NeutralPalette.shade950));
      expect(
        style.coordinateReadout.valueStyle?.color,
        equals(NeutralPalette.shade50),
      );
    });

    test('dark primary uses light neutral shade for contrast', () {
      expect(
        PlotTheme.dark().controlDock.iconColor,
        equals(NeutralPalette.shade50),
      );
      expect(
        PlotTheme.dark().selection.borderColor,
        equals(NeutralPalette.shade200),
      );
    });

    test('light/dark hover colors are different', () {
      expect(
        PlotTheme.light().controlDock.hoverColor,
        isNot(equals(PlotTheme.dark().controlDock.hoverColor)),
      );
    });

    test('foreground colors contrast against zinc surfaces', () {
      for (final style in [PlotTheme.light(), PlotTheme.dark()]) {
        expect(
          _contrastRatio(style.axisColor, style.backgroundColor),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            style.coordinateReadout.labelStyle!.color!,
            style.coordinateReadout.backgroundColor,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            style.coordinateReadout.valueStyle!.color!,
            style.coordinateReadout.backgroundColor,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            style.controlDock.iconColor,
            style.controlDock.backgroundColor,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            style.helpOverlay.textColor,
            style.helpOverlay.backgroundColor,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            style.helpOverlay.keyCapTextColor,
            style.helpOverlay.keyCapBackgroundColor,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            style.pinchZoomOverlay.textColor,
            style.pinchZoomOverlay.backgroundColor,
          ),
          greaterThanOrEqualTo(4.5),
        );
      }
    });

    test('the colors for paper stand out on white and also differ in gray', () {
      final theme = PlotTheme.print();
      expect(theme.backgroundColor, Colors.white);
      expect(theme.axisColor, Colors.black);
      final colors = theme.seriesColors!;
      for (final color in colors) {
        expect(_contrastRatio(color, Colors.white), greaterThanOrEqualTo(3));
      }
      for (final (a, b) in [
        for (var i = 1; i < colors.length; i++) (colors[i - 1], colors[i]),
        (colors.last, colors.first),
      ]) {
        expect(_contrastRatio(a, b), greaterThan(1.3), reason: '$a next to $b');
      }
    });

    test('resolved default grid contrasts in visual priority order', () {
      for (final style in [PlotTheme.light(), PlotTheme.dark()]) {
        final config = ResolvedConfig(
          theme: style,
          grid: const CartesianGrid(showSubMinor: true),
        );
        final grid = config.grid as CartesianGrid;
        final background = style.backgroundColor;
        final axisContrast = _contrastRatio(style.axisColor, background);
        final majorContrast = _contrastRatio(
          grid.color!.withValues(
            alpha: grid.color!.a * OpacityLayers.standard.major,
          ),
          background,
        );
        final minorContrast = _contrastRatio(
          _resolvedMinorGridColor(grid),
          background,
        );
        final subMinorContrast = _contrastRatio(
          _resolvedSubMinorGridColor(grid),
          background,
        );

        expect(axisContrast, greaterThan(majorContrast));
        expect(majorContrast, greaterThan(minorContrast));
        expect(minorContrast, greaterThan(subMinorContrast));
        expect(majorContrast, greaterThanOrEqualTo(2.4));
        expect(minorContrast, greaterThanOrEqualTo(1.6));
        expect(subMinorContrast, greaterThanOrEqualTo(1.2));
        expect(majorContrast - minorContrast, greaterThanOrEqualTo(0.7));
        expect(minorContrast - subMinorContrast, greaterThanOrEqualTo(0.3));
      }
    });

    test('light resolves the default grid to visible neutral shades', () {
      final light = ResolvedConfig(theme: PlotTheme.light());
      final lightGrid = light.grid as CartesianGrid;
      expect(lightGrid.color, equals(NeutralPalette.shade500));
      expect(lightGrid.minorColor, equals(NeutralPalette.shade400));
      expect(lightGrid.subMinorColor, equals(NeutralPalette.shade300));

      final dark = ResolvedConfig(theme: PlotTheme.dark());
      final darkGrid = dark.grid as CartesianGrid;
      expect(darkGrid.color, equals(NeutralPalette.shade500));
      expect(darkGrid.minorColor, equals(NeutralPalette.shade600));
      expect(darkGrid.subMinorColor, equals(NeutralPalette.shade700));
    });

    test('explicit grid colors are preserved during style resolution', () {
      const grid = CartesianGrid(
        color: Colors.green,
        minorColor: Colors.red,
        subMinorColor: Colors.blue,
      );
      final config = ResolvedConfig(theme: PlotTheme.dark(), grid: grid);
      final resolvedGrid = config.grid as CartesianGrid;
      expect(resolvedGrid.color, equals(Colors.green));
      expect(resolvedGrid.minorColor, equals(Colors.red));
      expect(resolvedGrid.subMinorColor, equals(Colors.blue));
    });
  });

  group('NeutralPalette', () {
    test('matches the canonical neutral ramp', () {
      expect(NeutralPalette.shade50.toARGB32(), equals(0xFFFAFAFA));
      expect(NeutralPalette.shade100.toARGB32(), equals(0xFFF4F4F5));
      expect(NeutralPalette.shade200.toARGB32(), equals(0xFFE4E4E7));
      expect(NeutralPalette.shade300.toARGB32(), equals(0xFFD4D4D8));
      expect(NeutralPalette.shade400.toARGB32(), equals(0xFFA1A1AA));
      expect(NeutralPalette.shade500.toARGB32(), equals(0xFF71717A));
      expect(NeutralPalette.shade600.toARGB32(), equals(0xFF52525B));
      expect(NeutralPalette.shade700.toARGB32(), equals(0xFF3F3F46));
      expect(NeutralPalette.shade800.toARGB32(), equals(0xFF27272A));
      expect(NeutralPalette.shade900.toARGB32(), equals(0xFF18181B));
      expect(NeutralPalette.shade950.toARGB32(), equals(0xFF09090B));
    });

    test('each step is darker than the previous one', () {
      const ramp = <Color>[
        NeutralPalette.shade50,
        NeutralPalette.shade100,
        NeutralPalette.shade200,
        NeutralPalette.shade300,
        NeutralPalette.shade400,
        NeutralPalette.shade500,
        NeutralPalette.shade600,
        NeutralPalette.shade700,
        NeutralPalette.shade800,
        NeutralPalette.shade900,
        NeutralPalette.shade950,
      ];
      for (var i = 1; i < ramp.length; i++) {
        expect(
          ramp[i].computeLuminance(),
          lessThan(ramp[i - 1].computeLuminance()),
          reason: 'shade-${i * 50 + 50} should be darker than its predecessor',
        );
      }
    });
  });

  group('SecondaryAxisSpec.copyWith', () {
    test('overrides fields', () {
      const c = SecondaryAxisSpec(yMin: 0, yMax: 10);
      final copy = c.copyWith(
        yMax: 20,
        style: const AxisStyle(title: 'custom'),
      );
      expect(copy.yMin, equals(0));
      expect(copy.yMax, equals(20));
      expect(copy.style.title, equals('custom'));
      expect(copy.style.showTickLabels, isTrue);
    });

    test('clears nullable fields via AxisStyle.copyWith(clearTitle: true)', () {
      const c = SecondaryAxisSpec(
        yMin: 0,
        yMax: 10,
        style: AxisStyle(title: 'old'),
      );
      final copy = c.copyWith(style: c.style.copyWith(clearTitle: true));
      expect(copy.style.title, isNull);
    });
  });
}

Color _resolvedMinorGridColor(CartesianGrid grid) {
  final baseColor = grid.color ?? NeutralPalette.shade500;
  final minor = grid.minorColor ?? baseColor;
  return minor.withValues(alpha: minor.a * OpacityLayers.standard.minor);
}

Color _resolvedSubMinorGridColor(CartesianGrid grid) {
  final baseColor = grid.color ?? NeutralPalette.shade500;
  final subMinor = grid.subMinorColor ?? baseColor;
  return subMinor.withValues(
    alpha: subMinor.a * OpacityLayers.standard.subMinor,
  );
}

double _contrastRatio(Color foreground, Color background) {
  final effectiveForeground = _composite(foreground, background);
  final foregroundLuminance = effectiveForeground.computeLuminance();
  final backgroundLuminance = background.computeLuminance();
  final lighter = foregroundLuminance > backgroundLuminance
      ? foregroundLuminance
      : backgroundLuminance;
  final darker = foregroundLuminance > backgroundLuminance
      ? backgroundLuminance
      : foregroundLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}

Color _composite(Color foreground, Color background) {
  final alpha = foreground.a;
  if (alpha >= 1) return foreground;
  return Color.fromARGB(
    0xFF,
    _compositeChannel(foreground.r, background.r, alpha),
    _compositeChannel(foreground.g, background.g, alpha),
    _compositeChannel(foreground.b, background.b, alpha),
  );
}

int _compositeChannel(double foreground, double background, double alpha) {
  return ((foreground * alpha + background * (1 - alpha)) * 255).round();
}
