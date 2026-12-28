import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/widgets/overlays/control_dock.dart';
import 'package:plotter/src/widgets/overlays/expression_legend.dart';

void main() {
  late PlotController controller;
  setUp(() => controller = PlotController());
  tearDown(() => controller.dispose());

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(400, 400),
    List<PlotSeries>? series,
    String? title,
    PlotTheme? theme,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          // No Scaffold: a plot brings what its texts need.
          child: Center(
            child: SizedBox.fromSize(
              size: size,
              child: Plot(
                controller: controller,
                spec: PlotSpec(
                  title: title,
                  series: series ?? [FunctionSeries(expression: 'x')],
                ),
                viewport: const ViewportSpec.square(10),
                theme: theme,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('taps', () {
    testWidgets('on a button act at once', (tester) async {
      await show(tester);
      await tester.tap(find.byIcon(Icons.add));
      // The first frame starts the animation, the second one moves it.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.panZoom.zoom, greaterThan(1));
      await tester.pumpAndSettle();
    });

    testWidgets('on a curve select it at once', (tester) async {
      await show(tester);
      await tester.tapAt(tester.getCenter(find.byType(Plot)));
      expect(controller.selectedSeries, isNotEmpty);
      await tester.pump(kDoubleTapTimeout);
    });

    testWidgets('twice reset the view and leave the selection', (tester) async {
      await show(tester);
      controller.mutatePanZoom((view) => view.copyWith(zoom: 3));
      final center = tester.getCenter(find.byType(Plot));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(controller.panZoom.zoom, 1);
      expect(controller.selectedSeries, isEmpty);
    });

    testWidgets('twice but slowly or far apart are two taps', (tester) async {
      await show(tester);
      controller.mutatePanZoom((view) => view.copyWith(zoom: 3));
      final center = tester.getCenter(find.byType(Plot));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(center + const Offset(-150, 0));
      await tester.pumpAndSettle();
      expect(controller.panZoom.zoom, 3);
    });
  });

  group('the legend', () {
    final many = [
      for (var i = 0; i < 30; i++)
        FunctionSeries(
          expression: 'x+$i',
          label: i == 0 ? 'A label that is much wider than the plot is' : null,
        ),
    ];

    testWidgets('leaves room for the plot and scrolls', (tester) async {
      await show(tester, series: many);
      final legend = find.byType(ExpressionLegend);
      final size = tester.getSize(
        find.descendant(of: legend, matching: find.byType(Container)).first,
      );
      expect(size.width, lessThanOrEqualTo(0.6 * 400));
      expect(size.height, lessThanOrEqualTo(0.5 * 400));
      expect(tester.takeException(), isNull);

      await tester.drag(legend, const Offset(0, -2000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('x+29'));
      expect(controller.selectedSeries, [many.last]);
      expect(controller.panZoom, const PanZoom());
      await tester.pumpAndSettle();
    });

    testWidgets('takes the size that the theme gives it', (tester) async {
      await show(
        tester,
        series: many,
        theme: const PlotTheme(legend: LegendStyle(maxExtent: Size(1, 0.2))),
      );
      final panel = find
          .descendant(
            of: find.byType(ExpressionLegend),
            matching: find.byType(Container),
          )
          .first;
      expect(tester.getSize(panel).height, lessThanOrEqualTo(0.2 * 400));
    });
  });

  testWidgets('the buttons stay inside a low plot', (tester) async {
    for (final size in const [Size(300, 160), Size(200, 100), Size(160, 60)]) {
      await show(tester, size: size);
      final plot = tester.getRect(find.byType(Plot));
      final buttons = find.descendant(
        of: find.byType(ControlDock),
        matching: find.byType(Icon),
      );
      expect(buttons, findsNWidgets(6));
      if (size.height < 100) continue;
      for (final button in buttons.evaluate()) {
        final rect = tester.getRect(find.byWidget(button.widget));
        expect(plot.contains(rect.topLeft), isTrue, reason: '$size');
        expect(plot.contains(rect.bottomRight), isTrue, reason: '$size');
      }
      expect(tester.takeException(), isNull);
    }
  });

  group('the title', () {
    testWidgets('has room of its own above the plot', (tester) async {
      await show(tester, title: 'Speed');
      final legend = tester.getRect(find.byType(ExpressionLegend));
      final plot = tester.getRect(find.byType(Plot));
      expect(legend.top - plot.top, greaterThan(24));
    });

    test('needs none without one, and keeps a larger padding', () {
      expect(ResolvedConfig().padding, EdgeInsets.zero);
      expect(ResolvedConfig(title: '').padding, EdgeInsets.zero);
      const wide = PlotTheme(padding: EdgeInsets.all(50));
      expect(
        ResolvedConfig(title: 'a', theme: wide).padding,
        const EdgeInsets.all(50),
      );
    });
  });

  group('text on the canvas', () {
    test('has the font of the theme and the size of the reader', () {
      final config = ResolvedConfig(
        theme: const PlotTheme(textStyle: TextStyle(fontFamily: 'Serif')),
        textScaler: const TextScaler.linear(1.5),
      );
      final style = config.textStyle(fontSize: 10);
      expect(style.fontFamily, 'Serif');
      expect(style.fontSize, 15);
      expect(style.color, config.theme.axisColor);
      expect(
        config.textStyle(style: const TextStyle(fontSize: 20)).fontSize,
        30,
      );
    });

    testWidgets('follows the app and the device', (tester) async {
      ResolvedConfig shown() =>
          tester.widget<ControlDock>(find.byType(ControlDock)).config;
      await show(tester, textScale: 1.5);
      expect(shown().textStyle().fontFamily, 'Roboto');
      expect(shown().textScaler.scale(10), 15);

      // Larger than twice leaves no room for the plot.
      await show(tester, textScale: 3);
      expect(shown().textScaler.scale(10), 20);
    });

    testWidgets('follows the app with a theme of its own too', (tester) async {
      TextStyle shown() => tester
          .widget<ControlDock>(find.byType(ControlDock))
          .config
          .textStyle();
      await show(tester, theme: PlotTheme.dark());
      expect(shown().fontFamily, 'Roboto');
      expect(shown().color, PlotTheme.dark().axisColor);

      await show(
        tester,
        theme: const PlotTheme(textStyle: TextStyle(letterSpacing: 2)),
      );
      expect(shown().fontFamily, 'Roboto');
      expect(shown().letterSpacing, 2);

      await show(
        tester,
        theme: const PlotTheme(textStyle: TextStyle(fontFamily: 'Serif')),
      );
      expect(shown().fontFamily, 'Serif');
    });
  });

  testWidgets('the card of a point scrolls in a small plot', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            height: 160,
            child: Plot(
              overlays: const [PoiDetailCardOverlay()],
              viewport: const ViewportSpec.square(5),
              spec: PlotSpec(
                series: [FunctionSeries(expression: 'x', label: 'a line')],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);
    await tester.pumpAndSettle();
    // It would have overflowed, which fails the test.
    expect(find.byType(PoiDetailCard), findsOneWidget);
    await tester.drag(find.text('(0, 0)'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.text('Tap blank space to close').hitTestable(), findsOneWidget);
  });

  testWidgets('texts look right without a Scaffold', (tester) async {
    await show(tester);
    final style = tester
        .widget<RichText>(
          find.descendant(
            of: find.byType(ExpressionLegend),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
    expect(style.decoration, isNot(TextDecoration.underline));
    expect(style.fontFamily, 'Roboto');
  });
}
