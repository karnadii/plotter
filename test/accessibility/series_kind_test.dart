import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Every series kind has a spoken name, and the interactive
/// data-area semantics node includes it ahead of the series label.
void main() {
  group('series-kind screen-reader labels', () {
    test('parity series types get distinct kind names', () {
      const loc = PlotLocalizations();
      final samples = <PlotSeries>[
        FunctionSeries(expression: 'x'),
        CircleSeries(center: PlotPoint.zero, radius: '1'),
        EllipseSeries(center: PlotPoint.zero, radiusX: '2', radiusY: '1'),
        RectangleSeries(center: PlotPoint.zero, width: '2', height: '1'),
        ConicSeries(a: '1', c: '1', f: '-1'),
        AngleSeries(
          point1: const PlotPoint.at(-1, 0),
          vertex: PlotPoint.zero,
          point2: const PlotPoint.at(0, 1),
        ),
        RegionBetweenSeries(upperExpression: 'x', lowerExpression: '0'),
        SlopeFieldSeries(expression: 'x - y'),
        TextSeries(text: 'label', position: PlotPoint('0', '0')),
        DotPlotSeries.fromValues(const [0.1, 0.2, 0.2], min: 0, max: 1),
        RegressionSeries(
          data: const [Offset(0, 0), Offset(1, 1)],
          model: RegressionModel.linear,
        ),
      ];
      final names = samples.map(loc.seriesKindLabel).toList();
      expect(names, [
        'Function',
        'Circle',
        'Ellipse',
        'Rectangle',
        'Conic section',
        'Angle',
        'Region',
        'Slope field',
        'Text',
        'Dot plot',
        'Regression',
      ]);
      expect(names.toSet(), hasLength(samples.length));
    });

    testWidgets('data-area readout speaks kind before label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 300,
            child: Plot(
              spec: PlotSpec(
                series: [FunctionSeries(expression: 'x', label: 'line')],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.semantics.byValue(RegExp('Function: line')), findsOne);
      handle.dispose();
    });
  });
}
