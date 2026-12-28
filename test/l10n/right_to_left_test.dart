import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/text_direction.dart';

import '../support/shapes.dart';

/// Writes numbers in Arabic digits.
class _ArabicDigits extends PlotLocalizations {
  const _ArabicDigits();

  @override
  String get decimalSeparator => '٫';

  @override
  String localizeNumber(String number) => super
      .localizeNumber(number)
      .replaceAllMapped(RegExp('[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
}

Widget _app(
  Widget child, [
  PlotLocalizations texts = const PlotLocalizations(),
]) => MaterialApp(
  localizationsDelegates: [
    PlotLocalizationsDelegate({'en': texts}),
  ],
  builder: (context, child) =>
      Directionality(textDirection: TextDirection.rtl, child: child!),
  home: Scaffold(body: child),
);

TextDirection? _directionOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).textDirection;

void main() {
  test('the first letter of a text decides on its direction', () {
    for (final text in ['', '-1.5', '(x+1)^2', 'y = مبيعات', 'Größe', '数学']) {
      expect(textDirectionOf(text), TextDirection.ltr, reason: text);
    }
    for (final text in ['مبيعات (2026)', '3 סדרות', '(أ)', 'ﻻ']) {
      expect(textDirectionOf(text), TextDirection.rtl, reason: text);
    }
  });

  test('a text on the canvas has its own direction', () {
    TextDirection? drawn(String text) => textsOf(
      TextSeries(text: text, position: PlotPoint.zero),
    )[text]!.textDirection;
    expect(drawn('مرحبا!'), TextDirection.rtl);
    expect(drawn('-x'), TextDirection.ltr);
  });

  testWidgets('formulas and numbers read the same in every app', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Plot(
          viewport: const ViewportSpec.square(10),
          spec: PlotSpec(
            series: [
              FunctionSeries(expression: '-x'),
              DataSeries(data: const [Offset(1, 2)], label: 'بيانات (أ)'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_directionOf(tester, '-x'), TextDirection.ltr);
    expect(_directionOf(tester, 'بيانات (أ)'), TextDirection.rtl);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(100, 500));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(150, 500));
    await tester.pumpAndSettle();
    final values = [
      for (final text in tester.widgetList<Text>(find.byType(Text)))
        if (RegExp(r'^-\d').hasMatch(text.data ?? '')) text.textDirection,
    ];
    expect(values, [TextDirection.ltr, TextDirection.ltr]);
  });

  test('two numbers in Arabic digits keep their places', () {
    final view = shapeContext(localizations: const _ArabicDigits());
    expect(
      view.formatPoint(-1.5, 2),
      '(${isolateDirection('-١٫٥')}, ${isolateDirection('٢')})',
    );
    expect(
      const _ArabicDigits().seriesName(
        CircleSeries(center: PlotPoint.zero, radius: '1'),
        2,
      ),
      'Circle ٣',
    );
  });

  testWidgets('a color scale runs from small to large like the axis', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Plot(
          spec: PlotSpec(
            series: [HeatmapSeries(expression: 'x', minZ: -4, maxZ: 7)],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('-4')).dx,
      lessThan(tester.getCenter(find.text('7')).dx),
    );
  });

  testWidgets('the keys in the help keep their order', (tester) async {
    await tester.pumpWidget(
      _app(
        Plot(
          spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.help_outline));
    await tester.pumpAndSettle();
    double at(String key) => tester.getCenter(find.text(key)).dx;
    expect(at('\u2190'), lessThan(at('\u2192')));
    expect(at('['), lessThan(at(']')));
    expect(at('+'), lessThan(at('\u2212')));
    expect(_directionOf(tester, '['), TextDirection.ltr);
    // Around them the help is mirrored.
    expect(
      tester.getTopRight(find.text('Move the view').first).dx,
      greaterThan(tester.getTopRight(find.text('\u2192')).dx),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
