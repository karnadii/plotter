import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  final parser = MathParser();

  group('comparison operators', () {
    test('FunctionSeries honors comparison-syntax domain predicates', () async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
      );
      final sampler = SyncExpressionSampler(parser: parser);

      Future<List<double>> xsFor(String predicate) async {
        final frame = await sampler.sample(
          PlotSampleRequest(
            spec: PlotSpec(
              series: [
                FunctionSeries(expression: 'x', domainPredicate: predicate),
              ],
            ),
            config: config,
            panZoom: const PanZoom(),
            size: const Size(400, 200),
            revision: 1,
          ),
        );
        return (frame.series.single as SampledCurveSeries).curve.points
            .where((p) => p.valid)
            .map((p) => p.x)
            .toList();
      }

      final positive = await xsFor('x > 0');
      expect(positive, isNotEmpty);
      expect(positive.every((x) => x > 0), isTrue);

      // The exact-zero contract makes == clip to a single sample region.
      final equal = await xsFor('x == 1');
      expect(equal.every((x) => (x - 1).abs() < 1e-9), isTrue);
    });

    test('unclassifiable implicit comparisons render a blank grid', () async {
      // Before comparison lowering these failed to parse (all NaN); without
      // the sampler guard they would evaluate and trace the WRONG contour
      // (e.g. `x != 0` would draw `x == 0`).
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
      );
      final sampler = SyncExpressionSampler(parser: parser);
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [ImplicitSeries(expression: 'x != 0')]),
          config: config,
          panZoom: const PanZoom(),
          size: const Size(200, 200),
          revision: 1,
        ),
      );
      final implicit = frame.series.single as SampledImplicitSeries;
      expect(
        implicit.grid.values.every((v) => v.isNaN),
        isTrue,
        reason: 'unclassifiable comparison must not draw a contour',
      );
    });
  });
}
