import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/axes/label_renderer.dart';

import '../support/shapes.dart';

class _Comma extends PlotLocalizations {
  const _Comma();

  @override
  String get decimalSeparator => ',';
}

class _MonthNames extends PlotLocalizations {
  const _MonthNames();

  @override
  String dateTick(DateTime date, DateTickUnit unit) => switch (unit) {
    DateTickUnit.month => 'month ${date.month}',
    _ => super.dateTick(date, unit),
  };

  @override
  String fullDate(DateTime date, DateTickUnit unit) =>
      '${date.day}.${date.month}.${date.year}';
}

PlotRenderContext _view({
  ViewportSpec viewport = const ViewportSpec(
    xMin: -1,
    xMax: 1,
    yMin: -1,
    yMax: 1,
    lockAspectRatio: false,
  ),
  ScaleSpec scale = const ScaleSpec(),
  PlotLocalizations localizations = const _Comma(),
}) => PlotRenderContext(
  ResolvedConfig(
    viewport: viewport,
    scale: scale,
    localizations: localizations,
  ),
  const PanZoom(),
  const Size(600, 400),
);

ViewportSpec _days(DateTime from, DateTime to) => ViewportSpec(
  xMin: from.millisecondsSinceEpoch.toDouble(),
  xMax: to.millisecondsSinceEpoch.toDouble(),
  yMin: 0,
  yMax: 10,
  lockAspectRatio: false,
);

const _dates = ScaleSpec(xAxisType: AxisType.dateTime);

Set<String> _ticks(PlotRenderContext ctx) => {
  for (final label in LabelRenderer.placeLabels(ctx)) label.text,
};

void main() {
  group('numbers', () {
    test('tick labels have the decimal separator of the language', () {
      expect(_ticks(_view()), containsAll(['-0,5', '0,5', '1']));
      expect(_ticks(_view()).where((text) => text.contains('.')), isEmpty);
      expect(
        _ticks(_view(localizations: const PlotLocalizations())),
        contains('0.5'),
      );
    });

    test('tick labels on a log axis have it too', () {
      final ticks = _ticks(
        _view(
          viewport: const ViewportSpec(
            xMin: 0.1,
            xMax: 0.9,
            yMin: 0.1,
            yMax: 0.9,
            lockAspectRatio: false,
          ),
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        ),
      );
      expect(ticks, contains('0,2'));
    });

    test('a comma keeps the two numbers of a place apart', () {
      expect(_view().formatPoint(0.5, -0.25), '(0,5; -0,25)');
      expect(
        _view(localizations: const PlotLocalizations()).formatPoint(0.5, -0.25),
        '(0.5, -0.25)',
      );
    });

    test('a closer look shows more decimals', () {
      String at(double range) => _view(
        viewport: ViewportSpec(
          xMin: 1.2345 - range,
          xMax: 1.2345 + range,
          yMin: 0,
          yMax: 1,
          lockAspectRatio: false,
        ),
      ).formatX(1.234567);
      expect(at(100), '1,23');
      expect(at(0.0001), startsWith('1,23456'));
    });

    test('labels in the plot have it', () {
      final drawn = <String>{
        for (final series in [
          ContourSeries(
            expression: 'x*x + y*y',
            levels: const [2.5],
            labeled: true,
          ),
          AngleSeries(
            point1: const PlotPoint.at(2, 0),
            vertex: PlotPoint.zero,
            point2: const PlotPoint.at(1, 2),
            measure: AngleUnit.radians,
          ),
          LineSeries(
            point1: PlotPoint.zero,
            point2: const PlotPoint.at(2, 1.5),
            showSlope: true,
          ),
          PointSeries(position: const PlotPoint.at(1.5, 0), showLabel: true),
          TextSeries(
            text: r'k = ${k}',
            position: PlotPoint.zero,
            substitutions: const {'k': 0.25},
          ),
        ])
          ...textsOf(series, const _Comma()).keys,
      };
      expect(
        drawn,
        containsAll(['2,5', '1,11 rad', '1,5', '(1,5; 0)', 'k = 0,25']),
      );
    });

    testWidgets('the color scale of the legend has it', (tester) async {
      await tester.pumpWidget(
        _app(
          const _Comma(),
          Plot(
            viewport: const ViewportSpec.square(1),
            spec: PlotSpec(
              series: [HeatmapSeries(expression: 'x', minZ: -0.5, maxZ: 0.5)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('-0,5'), findsOneWidget);
      expect(find.text('0,5'), findsOneWidget);
    });
  });

  group('dates', () {
    test('a place on a date axis is a date and not a number', () {
      final day = DateTime(2026, 3, 18, 14, 5, 9);
      String at(DateTime from, DateTime to) => _view(
        viewport: _days(from, to),
        scale: _dates,
      ).formatPoint(day.millisecondsSinceEpoch.toDouble(), 5.5);
      expect(at(DateTime(2026), DateTime(2027)), '(2026-03-18; 5,5)');
      expect(
        at(DateTime(2026, 3, 18), DateTime(2026, 3, 19)),
        '(2026-03-18 14:05; 5,5)',
      );
      expect(
        at(DateTime(2026, 3, 18, 14), DateTime(2026, 3, 18, 14, 6)),
        '(2026-03-18 14:05:09; 5,5)',
      );
    });

    test('a date that DateTime cannot hold is empty', () {
      final ctx = _view(
        viewport: _days(DateTime(2026), DateTime(2027)),
        scale: _dates,
      );
      expect(ctx.formatX(double.nan), '');
      expect(ctx.formatX(1e300), '');
    });

    test('an app can write its own dates', () {
      final ctx = _view(
        viewport: _days(DateTime(2026), DateTime(2026, 6)),
        scale: _dates,
        localizations: const _MonthNames(),
      );
      expect(_ticks(ctx), containsAll(['month 3', 'month 4']));
      expect(
        ctx.formatX(DateTime(2026, 3, 18).millisecondsSinceEpoch.toDouble()),
        '18.3.2026',
      );
    });

    testWidgets('the readout and the probe show the date', (tester) async {
      final viewport = _days(DateTime(2026), DateTime(2026, 6));
      await tester.pumpWidget(
        _app(
          const PlotLocalizations(),
          Plot(
            viewport: viewport,
            scale: _dates,
            overlays: const [ProbeOverlay()],
            spec: PlotSpec(series: const []),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(400, 100));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(const Offset(400, 300));
      await tester.pumpAndSettle();
      expect(find.textContaining(RegExp(r'^2026-03-1\d$')), findsOneWidget);
      expect(find.textContaining(RegExp(r'^\(2026-03-1\d, ')), findsOneWidget);
    });
  });

  test('a value in a text has no noise at its end', () {
    String text(double value) =>
        TextSeries.substituteValues(r'${v}', {'v': value});
    expect(text(0.1 + 0.2), '0.3');
    expect(text(2.5), '2.5');
    expect(text(1 / 3), '0.333333333333');
    expect(text(-4), '-4');
    expect(text(1e300), '1×10³⁰⁰');
  });
}

Widget _app(PlotLocalizations texts, Widget child) => MaterialApp(
  localizationsDelegates: [
    PlotLocalizationsDelegate({'en': texts}),
  ],
  home: Scaffold(body: child),
);
