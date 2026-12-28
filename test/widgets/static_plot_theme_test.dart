import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('StaticPlot theme fallback', () {
    final spec = PlotSpec(series: [FunctionSeries(expression: 'x')]);
    const viewport = ViewportSpec(xMin: -1, xMax: 1, yMin: -1, yMax: 1);

    Future<void> pumpInTheme(
      WidgetTester tester, {
      required ThemeData theme,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: StaticPlot(spec: spec, viewport: viewport),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('renders without error in dark theme', (tester) async {
      await pumpInTheme(tester, theme: ThemeData(brightness: Brightness.dark));
      expect(tester.takeException(), isNull);
      expect(find.byType(StaticPlot), findsOneWidget);
    });

    testWidgets('renders without error in light theme', (tester) async {
      await pumpInTheme(tester, theme: ThemeData(brightness: Brightness.light));
      expect(tester.takeException(), isNull);
      expect(find.byType(StaticPlot), findsOneWidget);
    });

    testWidgets('explicit style overrides theme', (tester) async {
      final customStyle = PlotTheme();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: StaticPlot(
                spec: spec,
                viewport: viewport,
                theme: customStyle,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
