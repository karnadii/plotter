import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/text_series_widget_layer.dart';

void main() {
  group('TextSeriesWidgetLayer', () {
    testWidgets('renders nothing when widgetSeries is empty', (tester) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextSeriesWidgetLayer(
              widgetSeries: const [],
              frame: null,
              ctx: ctx,
              builder: (_, _) => const SizedBox.shrink(),
            ),
          ),
        ),
      );

      expect(find.byType(TextSeriesWidgetLayer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'invokes textSeriesBuilder once per series with the same TextSeries',
      (tester) async {
        final config = ResolvedConfig(
          viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
        );
        final viewport = const PanZoom();
        final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

        final seriesA = TextSeries(
          text: 'A',
          position: PlotPoint('-0.5', '0.5'),
          widgetOverlay: true,
        );
        final seriesB = TextSeries(
          text: 'B',
          position: PlotPoint('0.5', '-0.5'),
          widgetOverlay: true,
        );

        final frame = PlotFrame(
          revision: 0,
          series: [
            SampledTextSeries(seriesA, x: -0.5, y: 0.5),
            SampledTextSeries(seriesB, x: 0.5, y: -0.5),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TextSeriesWidgetLayer(
                widgetSeries: [seriesA, seriesB],
                frame: frame,
                ctx: ctx,
                builder: (_, s) => Text('widget:${s.text}'),
              ),
            ),
          ),
        );

        expect(find.text('widget:A'), findsOneWidget);
        expect(find.text('widget:B'), findsOneWidget);
      },
    );

    testWidgets('places the widget at the screen-mapped (x, y)', (
      tester,
    ) async {
      // xMin/xMax = -1..1 maps world x to 0..400.
      // yMin/yMax = -1..1 maps world y to 300..0 (flipped).
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

      final series = TextSeries(
        text: 'x',
        position: PlotPoint('1', '1'),
        widgetOverlay: true,
      );
      final frame = PlotFrame(
        revision: 0,
        series: [SampledTextSeries(series, x: 1, y: 1)],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextSeriesWidgetLayer(
              widgetSeries: [series],
              frame: frame,
              ctx: ctx,
              builder: (_, s) => Text(s.text),
            ),
          ),
        ),
      );

      // World (1, 1) → top-right of the 400×300 body.
      // The widget's center (default TextAlign.center maps to
      // Alignment.center) should sit near (400, 0).
      final pos = tester.getCenter(find.text('x'));
      expect(pos.dx, greaterThan(300), reason: 'x=1 must map to right side');
      expect(pos.dy, lessThan(50), reason: 'y=1 must map to top');
    });

    testWidgets('skips series without a matching SampledTextSeries', (
      tester,
    ) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

      final seriesA = TextSeries(
        text: 'A',
        position: PlotPoint('0', '0'),
        widgetOverlay: true,
      );
      // Empty frame — no SampledTextSeries for seriesA.
      final frame = PlotFrame(revision: 0, series: const []);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextSeriesWidgetLayer(
              widgetSeries: [seriesA],
              frame: frame,
              ctx: ctx,
              builder: (_, s) => Text(s.text),
            ),
          ),
        ),
      );

      expect(find.text('A'), findsNothing);
    });

    testWidgets('skips series whose sampled (x, y) is NaN', (tester) async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1),
      );
      final viewport = const PanZoom();
      final ctx = PlotRenderContext(config, viewport, const Size(400, 300));

      final series = TextSeries(
        text: 'A',
        position: PlotPoint('0', '0'),
        widgetOverlay: true,
      );
      final frame = PlotFrame(
        revision: 0,
        series: [SampledTextSeries(series, x: double.nan, y: 0)],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextSeriesWidgetLayer(
              widgetSeries: [series],
              frame: frame,
              ctx: ctx,
              builder: (_, s) => Text(s.text),
            ),
          ),
        ),
      );

      expect(find.text('A'), findsNothing);
    });
  });

  group('TextSeries.widgetOverlay', () {
    test('false by default; canvas path remains the default', () {
      final s = TextSeries(text: 'plain', position: PlotPoint('0', '0'));
      expect(s.widgetOverlay, isFalse);
    });

    test('props includes widgetOverlay (pure-data flag)', () {
      final s = TextSeries(text: 'A', position: PlotPoint('0', '0'));
      // 9 own fields (including widgetOverlay & domainPredicate) + 6 base fields.
      expect(s.props.length, 15);
      expect(s.copyWith(widgetOverlay: true).props, contains(true));
    });

    test('widgetOverlay participates in equality and copyWith', () {
      final plain = TextSeries(text: 'A', position: PlotPoint('0', '0'));
      final opted = TextSeries(
        text: 'A',
        position: PlotPoint('0', '0'),
        widgetOverlay: true,
      );
      final optedViaCopy = plain.copyWith(widgetOverlay: true);
      expect(opted, equals(optedViaCopy));
      expect(plain, isNot(equals(opted)));
      expect(opted.copyWith(widgetOverlay: false), equals(plain));
    });
  });
}
