import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  final kinds = <String, PlotSeries Function(Color color)>{
    'function': (color) => FunctionSeries(expression: 'x', color: color),
    'parametric': (color) =>
        ParametricSeries(xExpression: 't', yExpression: 't', color: color),
    'polar': (color) => PolarSeries(rExpression: 'theta', color: color),
    'contour': (color) => ContourSeries(expression: 'x*y', color: color),
    'implicit': (color) => ImplicitSeries(expression: 'x*y = 1', color: color),
    'heatmap': (color) =>
        HeatmapSeries(expression: 'x*y', colors: [color, Colors.white]),
    'vector field': (color) =>
        VectorFieldSeries(dxExpression: 'x', dyExpression: 'y', color: color),
    'slope field': (color) => SlopeFieldSeries(expression: 'x', color: color),
    'region between': (color) => RegionBetweenSeries(
      upperExpression: 'x',
      lowerExpression: '0',
      color: color,
    ),
    'circle': (color) =>
        CircleSeries(center: PlotPoint.zero, radius: '1', color: color),
  };

  for (final MapEntry(key: name, value: make) in kinds.entries) {
    test('a $name with another color shows it at once', () async {
      final sampler = SyncExpressionSampler();
      Future<PlotSeries> shown(PlotSeries series) async {
        final frame = await sampler.sample(
          PlotSampleRequest(
            spec: PlotSpec(series: [series]),
            config: ResolvedConfig(viewport: const ViewportSpec.square(10)),
            panZoom: const PanZoom(),
            size: const Size(400, 300),
            revision: 1,
          ),
        );
        return frame.series.first.source;
      }

      await shown(make(Colors.red));
      final changed = make(Colors.blue);
      expect(await shown(changed), changed);
    });
  }

  test('many levels share what one may cost while something moves', () async {
    Future<int> valuesFor(PlotSamplingPhase phase, List<double> levels) async {
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(
            series: [ContourSeries(expression: 'x*y', levels: levels)],
          ),
          config: ResolvedConfig(viewport: const ViewportSpec.square(10)),
          panZoom: const PanZoom(),
          size: const Size(800, 600),
          revision: 1,
          phase: phase,
        ),
      );
      final sampled = frame.series.single as SampledContourSeries;
      return sampled.grid.values.length;
    }

    const one = [0.0];
    const many = [-4.0, -3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 4.0];
    final exact = await valuesFor(PlotSamplingPhase.settled, one);
    expect(await valuesFor(PlotSamplingPhase.settled, many), exact);
    final moving = await valuesFor(PlotSamplingPhase.interactive, one);
    expect(moving, lessThan(exact));
    expect(
      await valuesFor(PlotSamplingPhase.interactive, many),
      lessThan(moving / 2),
    );
  });

  test('the cells of a heatmap follow the canvas', () async {
    Future<SampledGrid> gridFor(
      Size size, {
      int? resolution,
      PlotSamplingPhase phase = PlotSamplingPhase.settled,
    }) async {
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(
            series: [HeatmapSeries(expression: 'x*y', resolution: resolution)],
          ),
          config: ResolvedConfig(viewport: const ViewportSpec.square(10)),
          panZoom: const PanZoom(),
          size: size,
          revision: 1,
          phase: phase,
        ),
      );
      return (frame.series.single as SampledHeatmapSeries).grid;
    }

    final wide = await gridFor(const Size(600, 300));
    expect(wide.columns, closeTo(100, 10));
    expect(wide.rows, closeTo(50, 10));
    expect(wide.values, hasLength(wide.columns * wide.rows));
    final moving = await gridFor(
      const Size(600, 300),
      phase: PlotSamplingPhase.interactive,
    );
    expect(moving.values.length, lessThan(wide.values.length / 2));
    final huge = await gridFor(const Size(4000, 3000));
    expect(huge.columns, HeatmapSeries.maxResolution);
    final fixed = await gridFor(const Size(600, 300), resolution: 12);
    expect((fixed.columns, fixed.rows), (12, 12));
    expect(
      HeatmapSeries(
        expression: 'x',
        resolution: 12,
      ).copyWith(clearResolution: true).resolution,
      isNull,
    );
  });
}
