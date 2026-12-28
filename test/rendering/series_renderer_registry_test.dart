// Guard tests for the built-in SeriesRendererRegistry table and the per-plot
// PlotRenderers that are the only way to add or override a renderer.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';

class _CustomSeries extends PlotSeries {
  _CustomSeries() : super(label: 'custom');

  @override
  List<Object?> get props => baseProps;

  @override
  String defaultLabel(int index) => 'Custom $index';
}

class _CustomRenderer extends SeriesRenderer {
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries series,
    Color color,
  ) {}
}

void main() {
  group('SeriesRendererRegistry', () {
    test('built-in subtypes stay exhaustively registered', () {
      final builtIns = <PlotSeries>[
        FunctionSeries(expression: 'x'),
        ParametricSeries.family(
          xExpressions: const ['t'],
          yExpressions: const ['t'],
        ),
        PolarSeries.family(rExpressions: const ['1']),
        ImplicitSeries(expression: 'x^2 + y^2 = 9'),
        ContourSeries(expression: 'x*x + y*y'),
        NumberLineSeries(min: '0', max: '1'),
        ImageSeries(center: PlotPoint.at(0, 0), width: 1, height: 1),
        SlopeFieldSeries(expression: 'y'),
        BoxPlotSeries(
          boxes: const [
            BoxPlotItem(position: 0, min: 0, q1: 1, median: 2, q3: 3, max: 4),
          ],
        ),
        HeatmapSeries(expression: 'x', minZ: 0, maxZ: 1),
        VectorFieldSeries(dxExpression: '1', dyExpression: '0'),
        VectorSeries(vectors: [VectorItem.at(x: 0, y: 0, dx: 1, dy: 0)]),
        PointSeries(position: PlotPoint('1', '2')),
        DataSeries(data: const [Offset(0, 0)]),
        TextSeries(text: 'a', position: PlotPoint('0', '0')),
        BarChartSeries(bars: const [BarChartItem(position: 0, length: 1)]),
        HistogramSeries(bins: const [HistogramItem(min: 0, max: 1, height: 1)]),
        FrequencyPolygonSeries(
          points: const [FrequencyPolygonPoint(x: 0, y: 1)],
        ),
        DotPlotSeries(dots: const [DotPlotItem(value: 0, stack: 0)]),
        RegressionSeries(data: const [Offset(0, 0), Offset(1, 1)]),
        TableSeries(
          columns: const [
            TableColumn.values('a', [1]),
          ],
        ),
        ComplexPointSeries(realExpression: '1', imaginaryExpression: '2'),
      ];
      for (final s in builtIns) {
        expect(
          SeriesRendererRegistry.rendererFor(s),
          isNotNull,
          reason: 'missing built-in renderer for ${s.runtimeType}',
        );
        expect(
          PlotPainterUtils.rendererFor(s),
          isNotNull,
          reason: 'painter delegate failed for ${s.runtimeType}',
        );
      }
      expect(SeriesRendererRegistry.hasBuiltIn<FunctionSeries>(), isTrue);
      expect(SeriesRendererRegistry.hasBuiltIn<_CustomSeries>(), isFalse);
    });

    test('a host series has no built-in renderer; a plot supplies one', () {
      final custom = _CustomSeries();
      expect(SeriesRendererRegistry.rendererFor(custom), isNull);
      expect(PlotPainterUtils.rendererFor(custom), isNull);

      final renderer = _CustomRenderer();
      final config = ResolvedConfig(
        renderers: PlotRenderers(series: {_CustomSeries: renderer}),
      );
      expect(
        PlotPainterUtils.rendererFor(custom, config: config),
        same(renderer),
      );
      // The table itself is read-only: nothing leaked into it.
      expect(SeriesRendererRegistry.rendererFor(custom), isNull);
    });

    test('a per-plot renderer overrides a built-in on that plot only', () {
      final series = FunctionSeries(expression: 'x');
      final builtIn = SeriesRendererRegistry.rendererFor(series);
      final renderer = _CustomRenderer();
      final overridden = ResolvedConfig(
        renderers: PlotRenderers(series: {FunctionSeries: renderer}),
      );

      expect(
        PlotPainterUtils.rendererFor(series, config: overridden),
        same(renderer),
      );
      expect(
        PlotPainterUtils.rendererFor(series, config: ResolvedConfig()),
        same(builtIn),
      );
      expect(SeriesRendererRegistry.rendererFor(series), same(builtIn));
    });
  });
}
