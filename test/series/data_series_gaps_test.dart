import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import '../support/shapes.dart';

void main() {
  const gap = Offset(0, double.nan);

  Future<SampledDataSeries> sampled(DataSeries series) async {
    final frame = await SyncExpressionSampler().sample(
      PlotSampleRequest(
        spec: PlotSpec(series: [series]),
        config: ResolvedConfig(),
        panZoom: const PanZoom(),
        size: const Size(400, 400),
        revision: 0,
      ),
    );
    return frame.series.single as SampledDataSeries;
  }

  test('a missing value leaves a gap in the line', () async {
    final line = DataSeries(
      data: const [
        Offset(-4, 1),
        Offset(-2, 1),
        gap,
        Offset(2, 1),
        Offset(4, 1),
      ],
      showLines: true,
      showPoints: false,
    );
    expect(await inkAt(line, const Offset(-3, 1)), greaterThan(0));
    expect(await inkAt(line, const Offset(0, 1)), 0);
    expect(await inkAt(line, const Offset(3, 1)), greaterThan(0));
  });

  test('a condition on x leaves the same gap', () async {
    final line = DataSeries(
      data: const [Offset(-4, 1), Offset(-2, 1), Offset(2, 1), Offset(4, 1)],
      showLines: true,
      showPoints: false,
      domainPredicate: 'abs(x) > 3',
    );
    expect(await inkAt(line, const Offset(0, 1)), 0);
  });

  test('missing values take no part in the fit', () async {
    final series = DataSeries(data: const [Offset(1, 2), gap, Offset(3, 9)]);
    final frame = await SyncExpressionSampler().sample(
      PlotSampleRequest(
        spec: PlotSpec(series: [series]),
        config: ResolvedConfig(),
        panZoom: const PanZoom(),
        size: const Size(400, 400),
        revision: 0,
      ),
    );
    final view = frame.fittedViewport!;
    expect(view.xMin, inInclusiveRange(0, 1));
    expect(view.yMax, inInclusiveRange(9, 11));
  });

  test('a series whose condition never holds shows nothing', () async {
    expect((await sampled(DataSeries(data: const [Offset(1, 2)]))).data, const [
      Offset(1, 2),
    ]);
    final frame = await SyncExpressionSampler().sample(
      PlotSampleRequest(
        spec: PlotSpec(
          series: [
            DataSeries(data: const [Offset(1, 2)], domainPredicate: 'x > 5'),
          ],
        ),
        config: ResolvedConfig(),
        panZoom: const PanZoom(),
        size: const Size(400, 400),
        revision: 0,
      ),
    );
    expect(frame.series.whereType<SampledDataSeries>(), isEmpty);
  });

  test('infinity is an error', () {
    expect(
      () => DataSeries(data: const [Offset(0, double.infinity)]),
      throwsArgumentError,
    );
  });
}
