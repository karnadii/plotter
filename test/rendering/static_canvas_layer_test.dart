import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/widgets/static_canvas_layer.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

PlotFrame _frame() =>
    PlotFrame(series: const [], revision: 0, status: PlotSampleStatus.complete);

/// Guards for the shared static canvas layer (task 1.3.2). Both plot widgets
/// must compose chrome and series painting from the same two widgets so the
/// config/viewport/context inputs cannot drift between them.
void main() {
  group('shared static canvas layer', () {
    testWidgets('layers build the expected painters from their inputs', (
      tester,
    ) async {
      const configSize = Size(240, 180);
      final config = ResolvedConfig(theme: PlotTheme.light());
      const viewport = PanZoom();
      final ctx = PlotRenderContext(config, viewport, configSize);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: configSize.width,
            height: configSize.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ChromeCanvasLayer(config: config, panZoom: viewport, ctx: ctx),
                StaticSeriesCanvas(
                  frame: _frame(),
                  config: config,
                  panZoom: viewport,
                  ctx: ctx,
                ),
              ],
            ),
          ),
        ),
      );

      final chrome = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is ChromePlotPainter,
        ),
      );
      final series = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is StaticPlotPainter,
        ),
      );
      expect((chrome.painter! as ChromePlotPainter).ctx, same(ctx));
      expect((series.painter! as StaticPlotPainter).ctx, same(ctx));
      expect((series.painter! as StaticPlotPainter).frame.series, isEmpty);
    });

    testWidgets('StaticPlot composes the shared layers', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 200,
            height: 200,
            child: StaticPlot(spec: PlotSpec(series: [])),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(ChromeCanvasLayer), findsOneWidget);
      expect(find.byType(StaticSeriesCanvas), findsOneWidget);
    });

    testWidgets('Plot composes the shared layers', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 200,
            height: 200,
            child: Plot(spec: PlotSpec(series: [])),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(ChromeCanvasLayer), findsOneWidget);
      expect(find.byType(StaticSeriesCanvas), findsOneWidget);
    });
  });
}
