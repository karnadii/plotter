import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/chrome_plot_painter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/widgets/overlays/expression_legend.dart';
import 'package:plotter/src/widgets/overlays/latex_annotation_layer.dart';

void main() {
  group('StaticPlot rendering layers', () {
    testWidgets(
      'renders ChromePlotPainter, StaticPlotPainter, and ExpressionLegend',
      (tester) async {
        final spec = PlotSpec(
          series: [FunctionSeries(expression: 'sin(x)', label: 'sin(x)')],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 300,
                child: StaticPlot(spec: spec),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final customPaints = tester.widgetList<CustomPaint>(
          find.byType(CustomPaint),
        );
        final hasChromePainter = customPaints.any(
          (cp) => cp.painter is ChromePlotPainter,
        );
        final hasStaticPainter = customPaints.any(
          (cp) => cp.painter is StaticPlotPainter,
        );

        expect(
          hasChromePainter,
          isTrue,
          reason: 'ChromePlotPainter must be present',
        );
        expect(
          hasStaticPainter,
          isTrue,
          reason: 'StaticPlotPainter must be present',
        );
        expect(find.byType(ExpressionLegend), findsOneWidget);
        expect(find.text('sin(x)'), findsOneWidget);
      },
    );

    testWidgets('renders LatexAnnotationLayer when latexAnnotations provided', (
      tester,
    ) async {
      final spec = PlotSpec(series: [FunctionSeries(expression: 'sin(x)')]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: StaticPlot(
                spec: spec,
                annotations: const [
                  LatexAnnotation(x: 0, y: 0, latex: r'\sin(x)'),
                ],
                latexBuilder: (context, a) => Text(a.latex),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LatexAnnotationLayer), findsOneWidget);
      expect(find.text(r'\sin(x)'), findsOneWidget);
    });

    testWidgets('hides ExpressionLegend when showLegend is false', (
      tester,
    ) async {
      final spec = PlotSpec(
        series: [FunctionSeries(expression: 'sin(x)', label: 'sin(x)')],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: StaticPlot(
                spec: spec,
                theme: PlotTheme(legend: const LegendStyle(showLegend: false)),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('sin(x)'), findsNothing);
    });
  });
}
