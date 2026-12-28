import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/widgets/overlays/control_dock.dart';
import 'package:plotter/src/widgets/overlays/expression_legend.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

/// Minimal host overlay used to pin add-order and live-viewport plumbing.
class _ProbeOverlay extends PlotOverlay {
  final String tag;

  const _ProbeOverlay(this.tag);

  @override
  Widget build(BuildContext context, PlotOverlayContext plot) {
    return Text('host:$tag:${plot.panZoom.panX.toStringAsFixed(1)}');
  }
}

/// Guards for the overlay-stack extraction (task 1.3.1). The composition
/// moved verbatim into `plot_overlay_stack.dart`; these tests pin the two
/// contracts that refactor must not change: built-in layers render at a
/// small canvas, and cursor traffic never rebuilds the painted layers.
void main() {
  Future<void> pumpPlot(
    WidgetTester tester, {
    List<PlotOverlay> overlays = const [],
  }) {
    return tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 200,
          height: 200,
          child: Plot(
            spec: PlotSpec(
              series: [FunctionSeries(expression: 'x', label: 'line')],
            ),
            theme: PlotTheme.light(),
            interaction: const PlotInteraction(enableSnapToCurve: false),
            viewport: const ViewportSpec(
              xMin: -10,
              xMax: 10,
              yMin: -10,
              yMax: 10,
              lockAspectRatio: false,
            ),
            overlays: overlays,
          ),
        ),
      ),
    );
  }

  CustomPaint painterOf<T extends CustomPainter>(WidgetTester tester) {
    final finder = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is T,
    );
    expect(finder, findsOneWidget, reason: 'single $T expected');
    return tester.widget<CustomPaint>(finder);
  }

  group('PlotOverlayStack composition', () {
    testWidgets('small canvas renders the full built-in stack', (tester) async {
      await pumpPlot(tester);
      await tester.pump();
      await tester.pump();

      // All three chrome widgets survive the extraction. A Stack overflow
      // at 200x200 would surface as a FlutterError and fail this test.
      expect(find.byType(ControlDock), findsOneWidget);
      expect(find.byType(ExpressionLegend), findsOneWidget);
      expect(find.byType(Plot), findsOneWidget);
    });

    testWidgets('host overlays render in add order with live viewport', (
      tester,
    ) async {
      await pumpPlot(
        tester,
        overlays: const [_ProbeOverlay('a'), _ProbeOverlay('b')],
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('host:a:0.0'), findsOneWidget);
      expect(find.text('host:b:0.0'), findsOneWidget);
      final texts = tester
          .widgetList<Text>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Text && (widget.data?.startsWith('host:') ?? false),
            ),
          )
          .map((text) => text.data)
          .toList();
      expect(texts, ['host:a:0.0', 'host:b:0.0']);
    });

    testWidgets('cursor traffic still leaves painted layers untouched', (
      tester,
    ) async {
      await pumpPlot(tester);
      await tester.pump();
      await tester.pump();

      final chromeBefore = painterOf<ChromePlotPainter>(tester).painter;
      final staticBefore = painterOf<StaticPlotPainter>(tester).painter;
      final overlayBefore = painterOf<InteractiveOverlayPainter>(tester)
          .painter;

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer();
      final center = tester.getCenter(find.byType(Plot));
      await gesture.moveTo(center);
      await tester.pump();
      for (var i = 1; i <= 6; i++) {
        await gesture.moveTo(center + Offset(8.0 * i, 5.0 * i));
        await tester.pump();
      }

      expect(painterOf<ChromePlotPainter>(tester).painter, same(chromeBefore));
      expect(painterOf<StaticPlotPainter>(tester).painter, same(staticBefore));
      // The overlay painter is the one layer that MUST rebuild on cursor
      // traffic so the snap highlight tracks the pointer.
      expect(
        identical(
          painterOf<InteractiveOverlayPainter>(tester).painter,
          overlayBefore,
        ),
        isFalse,
      );
    });
  });
}
