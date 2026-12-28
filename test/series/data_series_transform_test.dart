import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('DataSeriesTransform', () {
    test('applies scale, rotation, then translation around the origin', () {
      const transform = DataSeriesTransform(
        origin: Offset(1, 1),
        scale: Offset(2, 3),
        rotation: math.pi / 2,
        translation: Offset(4, -2),
      );

      final transformed = transform.apply(const Offset(2, 2));

      expect(transformed.dx, closeTo(2, 1e-12));
      expect(transformed.dy, closeTo(1, 1e-12));
    });

    test('positive rotation is counter-clockwise in data space', () {
      const transform = DataSeriesTransform(rotation: math.pi / 2);

      final transformed = transform.apply(const Offset(1, 0));

      expect(transformed.dx, closeTo(0, 1e-12));
      expect(transformed.dy, closeTo(1, 1e-12));
    });

    test('identity transform returns an unmodifiable copy', () async {
      const data = [Offset(-1, -1), Offset(1, 1)];
      final series = DataSeries(data: data);
      final sampler = SyncExpressionSampler();
      final future = sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: ResolvedConfig(viewport: const ViewportSpec.square(10)),
          panZoom: const PanZoom(),
          size: const Size(200, 100),
          revision: 1,
        ),
      );

      expect(future, isA<SynchronousFuture<PlotFrame>>());
      final sampled = (await future).series.single as SampledDataSeries;
      // No aliasing — the sampled frame must survive caller-side
      // mutation of the series list.
      expect(identical(sampled.data, data), isFalse);
      expect(sampled.data, data);
      expect(
        () => sampled.data.add(const Offset(0, 0)),
        throwsUnsupportedError,
      );
    });

    test('sampler emits transformed points', () async {
      final series = DataSeries(
        data: const [Offset(1, 2), Offset(-1, 0)],
        transform: const DataSeriesTransform(
          scale: Offset(2, 3),
          translation: Offset(5, -1),
        ),
      );
      final sampler = SyncExpressionSampler();

      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: ResolvedConfig(viewport: const ViewportSpec.square(10)),
          panZoom: const PanZoom(),
          size: const Size(200, 100),
          revision: 2,
        ),
      );

      final sampled = frame.series.single as SampledDataSeries;
      expect(sampled.data, const [Offset(7, 5), Offset(3, -1)]);
    });
  });

  group('SeriesStyle fill', () {
    test('copyWith preserves and clears fill fields', () {
      const style = SeriesStyle(
        color: Colors.red,
        fillColor: Colors.blue,
        fillOpacity: 0.6,
      );

      expect(style.copyWith(lineWidth: 4.0).fillColor, Colors.blue);
      expect(style.copyWith(lineWidth: 4.0).fillOpacity, 0.6);
      expect(style.copyWith(clearFillColor: true).fillColor, isNull);
      expect(style.copyWith(clearFillOpacity: true).fillOpacity, isNull);
    });
  });
}
