// Every PlotSeries subtype carries a
// domainPredicate, and discrete sampled types honor it.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('universal domainPredicate', () {
    test('mutating the predicate changes equality on every sampled family', () {
      final pairs = <({PlotSeries a, PlotSeries b})>[
        (
          a: PointSeries(
            position: PlotPoint('1', '2'),
            domainPredicate: 'x > 0',
          ),
          b: PointSeries(
            position: PlotPoint('1', '2'),
            domainPredicate: 'x < 0',
          ),
        ),
        (
          a: DataSeries(data: const [Offset(1, 1)], domainPredicate: 'x > 0'),
          b: DataSeries(data: const [Offset(1, 1)], domainPredicate: 'x < 0'),
        ),
        (
          a: FunctionSeries(expression: 'x', domainPredicate: 'x > 0'),
          b: FunctionSeries(expression: 'x', domainPredicate: 'x < 0'),
        ),
        (
          a: TextSeries(
            text: 'hi',
            position: PlotPoint('0', '0'),
            domainPredicate: 'x > 0',
          ),
          b: TextSeries(
            text: 'hi',
            position: PlotPoint('0', '0'),
            domainPredicate: 'x < 0',
          ),
        ),
      ];
      for (final pair in pairs) {
        expect(
          pair.a,
          isNot(equals(pair.b)),
          reason: '${pair.a.runtimeType} must include domainPredicate in props',
        );
      }
    });

    test('copyWith preserves and clears the predicate', () {
      final series = PointSeries(
        position: PlotPoint('1', '2'),
        domainPredicate: 'x > 0',
      );
      expect(series.copyWith().domainPredicate, 'x > 0');
      expect(
        series.copyWith(clearDomainPredicate: true).domainPredicate,
        isNull,
      );
      expect(
        series.copyWith(domainPredicate: 'y < 0').domainPredicate,
        'y < 0',
      );

      // TextSeries has a different constructor/copyWith shape (showInLegend
      // defaults to false) and was the one type the mechanical rollout missed.
      final text = TextSeries(
        text: 'hi',
        position: PlotPoint('0', '0'),
        domainPredicate: 'x > 0',
      );
      expect(text.copyWith().domainPredicate, 'x > 0');
      expect(text.copyWith(domainPredicate: 'x < 0').domainPredicate, 'x < 0');
    });

    test('points, texts and data are filtered by the predicate', () async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
      );
      final sampler = SyncExpressionSampler(parser: MathParser());

      Future<PlotFrame> sample(PlotSeries series) => sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: config,
          panZoom: const PanZoom(),
          size: const Size(300, 200),
          revision: 1,
        ),
      );

      final hiddenPoint = await sample(
        PointSeries(position: PlotPoint('-1', '0'), domainPredicate: 'x > 0'),
      );
      expect(hiddenPoint.series, isEmpty);

      final shownPoint = await sample(
        PointSeries(position: PlotPoint('1', '0'), domainPredicate: 'x > 0'),
      );
      expect(shownPoint.series, hasLength(1));

      for (final (x, count) in const [('-1', 0), ('1', 1)]) {
        final text = await sample(
          TextSeries(
            text: 'here',
            position: PlotPoint(x, '0'),
            domainPredicate: 'x > 0',
          ),
        );
        expect(text.series, hasLength(count), reason: 'text at $x');
      }

      final data = await sample(
        DataSeries(
          data: const [Offset(-1, 0), Offset(1, 0)],
          domainPredicate: 'x > 0',
        ),
      );
      final sampled = data.series.single as SampledDataSeries;
      expect(sampled.data.where((point) => point.isFinite), const [
        Offset(1, 0),
      ]);
    });

    test('curve predicates are applied once with the sweep variable', () async {
      final config = ResolvedConfig(
        viewport: const ViewportSpec(xMin: -2, xMax: 2, yMin: -2, yMax: 2),
      );
      final sampler = SyncExpressionSampler(parser: MathParser());
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(
            series: [
              ParametricSeries(
                xExpression: 't',
                yExpression: 't',
                tMin: '0',
                tMax: '4',
                domainPredicate: 't > 2',
              ),
            ],
          ),
          config: config,
          panZoom: const PanZoom(),
          size: const Size(400, 200),
          revision: 1,
        ),
      );
      final curve = (frame.series.single as SampledCurveSeries).curve;
      final xs = curve.points.where((p) => p.valid).map((p) => p.x).toList();
      expect(xs, isNotEmpty);
      // If the post-filter also ran with `x`, every sample would be kept or
      // the t-domain would be lost; only t>2 points must survive.
      expect(xs.every((x) => x > 2), isTrue);
    });
  });
}
