import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

Finder findTooltip(Pattern message) => find.byWidgetPredicate((widget) {
  if (widget is! Tooltip) return false;
  final text = widget.message ?? widget.richMessage?.toPlainText() ?? '';
  return message is RegExp ? message.hasMatch(text) : text == message;
});

class _Indonesian extends PlotLocalizations {
  const _Indonesian();

  @override
  String get decimalSeparator => ',';
  @override
  String get dockZoomIn => 'Perbesar';
  @override
  String seriesKindLabel(PlotSeries series) => switch (series) {
    CircleSeries() => 'Lingkaran',
    _ => super.seriesKindLabel(series),
  };
}

class _Named extends PlotLocalizations {
  const _Named(this.name);

  final String name;

  @override
  String get dockZoomIn => name;
}

final _spec = PlotSpec(
  series: [
    CircleSeries(center: const PlotPoint.at(1.5, 0), radius: '2'),
    FunctionSeries(expression: 'x'),
  ],
);

Widget _app(
  Locale locale,
  Widget child, [
  Map<String, PlotLocalizations> texts = const {'id': _Indonesian()},
]) => MaterialApp(
  locale: locale,
  supportedLocales: [locale],
  localizationsDelegates: [
    PlotLocalizationsDelegate(texts),
    // The app itself only knows English here.
    const _AnyLocale<MaterialLocalizations>(
      DefaultMaterialLocalizations.delegate,
    ),
    const _AnyLocale<CupertinoLocalizations>(
      DefaultCupertinoLocalizations.delegate,
    ),
    const _AnyLocale<WidgetsLocalizations>(
      DefaultWidgetsLocalizations.delegate,
    ),
  ],
  home: Scaffold(body: child),
);

/// Gives the English texts of Flutter to every language.
class _AnyLocale<T> extends LocalizationsDelegate<T> {
  const _AnyLocale(this.english);

  final LocalizationsDelegate<T> english;

  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<T> load(Locale locale) => english.load(const Locale('en'));
  @override
  bool shouldReload(_AnyLocale<T> old) => false;
}

void main() {
  group('PlotLocalizationsDelegate', () {
    PlotLocalizations textsFor(
      Locale locale,
      Map<String, PlotLocalizations> all,
    ) {
      late PlotLocalizations found;
      // Without waiting: a delegate that needs a moment leaves the app blank.
      PlotLocalizationsDelegate(all).load(locale).then((it) => found = it);
      return found;
    }

    test('the closest language is taken', () {
      const texts = {
        'pt': _Named('pt'),
        'pt-BR': _Named('pt-BR'),
        'zh': _Named('zh'),
        'zh-Hant': _Named('zh-Hant'),
        'sr_Latn_RS': _Named('sr-Latn-RS'),
      };
      String of(String language, [String? country, String? script]) => textsFor(
        Locale.fromSubtags(
          languageCode: language,
          countryCode: country,
          scriptCode: script,
        ),
        texts,
      ).dockZoomIn;
      expect(of('pt'), 'pt');
      expect(of('pt', 'PT'), 'pt');
      expect(of('pt', 'BR'), 'pt-BR');
      expect(of('zh', 'TW', 'Hant'), 'zh-Hant');
      expect(of('zh', 'CN', 'Hans'), 'zh');
      expect(of('sr', 'RS', 'Latn'), 'sr-Latn-RS');
      expect(of('fr'), 'Zoom In');
    });

    test('it loads again only when the texts change', () {
      const old = PlotLocalizationsDelegate({'id': _Indonesian()});
      bool reloads(Map<String, PlotLocalizations> texts) =>
          PlotLocalizationsDelegate(texts).shouldReload(old);
      expect(reloads(const {'id': _Indonesian()}), isFalse);
      expect(reloads(const {'id': _Named('x')}), isTrue);
    });

    testWidgets('the first frame shows the plot already', (tester) async {
      await tester.pumpWidget(
        _app(const Locale('id'), StaticPlot(spec: _spec)),
      );
      expect(find.byType(StaticPlot), findsOneWidget);
    });
  });

  testWidgets('without a delegate the texts are English', (tester) async {
    late PlotLocalizations texts;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          texts = PlotLocalizations.of(context);
          return const SizedBox();
        },
      ),
    );
    expect(texts.dockZoomIn, 'Zoom In');
    expect(texts.poiKindLabel(PoiKind.root), 'Root');
  });

  testWidgets('another language changes the plot that is there', (
    tester,
  ) async {
    Future<void> show(Locale locale) async {
      await tester.pumpWidget(_app(locale, Plot(spec: _spec)));
      await tester.pumpAndSettle();
    }

    await show(const Locale('en'));
    expect(find.text('Circle 1'), findsOneWidget);
    expect(findTooltip('Zoom In (+)'), findsOneWidget);
    await show(const Locale('id'));
    expect(find.text('Lingkaran 1'), findsOneWidget);
    expect(findTooltip('Perbesar (+)'), findsOneWidget);
    await show(const Locale('en'));
    expect(find.text('Circle 1'), findsOneWidget);
  });

  group('the name of a series', () {
    const english = PlotLocalizations();

    test('is its label, its formula, or its kind and number', () {
      final circle = CircleSeries(center: PlotPoint.zero, radius: '1');
      expect(english.seriesName(circle.copyWith(label: 'wheel'), 2), 'wheel');
      expect(english.seriesName(FunctionSeries(expression: 'x^2'), 2), 'x^2');
      expect(english.seriesName(circle, 2), 'Circle 3');
    });

    test('is counted for every kind without a formula', () {
      const a = PlotPoint.zero;
      const b = PlotPoint.at(1, 0);
      const c = PlotPoint.at(0, 1);
      const data = [Offset.zero, Offset(1, 1)];
      final names = {
        for (final series in <PlotSeries>[
          SegmentSeries(start: a, end: b),
          LineSeries(point1: a, point2: b),
          RaySeries(origin: a, through: b),
          CircleSeries(center: a, radius: '1'),
          EllipseSeries(center: a, radiusX: '1', radiusY: '2'),
          RectangleSeries(center: a, width: '1', height: '2'),
          PolygonSeries(vertices: const [a, b, c]),
          BezierSeries(points: const [a, b, c], degree: 2),
          ArcSeries(center: a, radius: '1', startAngle: '0', endAngle: '1'),
          AngleSeries(point1: b, vertex: a, point2: c),
          ConicSeries(a: '1', c: '1', f: '-1'),
          DataSeries(data: data),
          RegressionSeries(data: data, model: RegressionModel.linear),
          BoxPlotSeries(
            boxes: [
              BoxPlotItem(position: 0, min: 0, q1: 1, median: 2, q3: 3, max: 4),
            ],
          ),
          DotPlotSeries.fromValues(const [0.1, 0.2], min: 0, max: 1),
          ImageSeries(center: a, width: 1, height: 1),
          RegionBetweenSeries(upperExpression: 'x', lowerExpression: '0'),
        ])
          english.seriesName(series, 0),
      };
      expect(names, {
        'Segment 1',
        'Line 1',
        'Ray 1',
        'Circle 1',
        'Ellipse 1',
        'Rectangle 1',
        'Polygon 1',
        'Bézier curve 1',
        'Arc 1',
        'Angle 1',
        'Conic section 1',
        'Data series 1',
        'Regression 1',
        'Box plot 1',
        'Dot plot 1',
        'Image 1',
        'Region 1',
      });
    });

    test('holds numbers in the notation of the language', () {
      const indonesian = _Indonesian();
      String name(PlotSeries series) => indonesian.seriesName(series, 0);
      expect(
        name(PointSeries(position: const PlotPoint.at(-1.5, 2))),
        '(-1,5; 2)',
      );
      expect(name(PointSeries(position: PlotPoint('a', 'b'))), '(a, b)');
      expect(
        name(
          TextSeries(
            text: r'a = ${a} m.',
            position: PlotPoint.zero,
            substitutions: const {'a': 2.5},
          ),
        ),
        'a = 2,5 m.',
      );
      // A formula stays what the parser reads.
      expect(name(FunctionSeries(expression: '1.5*x')), '1.5*x');
    });
  });
}
