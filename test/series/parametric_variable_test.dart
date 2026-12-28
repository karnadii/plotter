// Naming the parameter of a parametric curve.

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

Future<SampledCurveSeries> _sample(
  ParametricSeries series, {
  Map<String, double> parameters = const {},
}) async {
  final frame = await SyncExpressionSampler().sample(
    PlotSampleRequest(
      spec: PlotSpec(series: [series]),
      config: ResolvedConfig(),
      panZoom: const PanZoom(),
      size: const ui.Size(400, 300),
      revision: 1,
      parameters: PlotParameters(parameters),
    ),
  );
  return frame.series.single as SampledCurveSeries;
}

void main() {
  group('ParametricSeries.variable', () {
    test('defaults to t and is forwarded by the single factory', () {
      expect(
        ParametricSeries.family(
          xExpressions: ['t'],
          yExpressions: ['t'],
        ).variable,
        't',
      );
      expect(
        ParametricSeries(
          xExpression: 'u',
          yExpression: 'u',
          variable: 'u',
        ).variable,
        'u',
      );
    });

    test('rejects non-identifier names', () {
      for (final name in ['', '1u', 'a-b', 'a b', 'u.x']) {
        expect(
          () => ParametricSeries.family(
            xExpressions: ['t'],
            yExpressions: ['t'],
            variable: name,
          ),
          throwsArgumentError,
          reason: 'name=$name',
        );
      }
    });

    test('copyWith changes the name and preserves every other field', () {
      final base = ParametricSeries(
        xExpression: 'sin(u)',
        yExpression: 'cos(u)',
        variable: 'u',
        tMin: '0',
        tMax: '3',
      );
      final copy = base.copyWith(variable: 'phi');
      expect(copy.variable, 'phi');
      expect(copy.xExpressions, base.xExpressions);
      expect(copy.yExpressions, base.yExpressions);
      expect(copy.tMin, base.tMin);
      expect(copy.tMax, base.tMax);
      expect(base, isNot(copy));
      expect(base.props, contains('u'));
      expect(copy.props, contains('phi'));
    });

    test('a custom name samples the same curve as t', () async {
      const fullTurn = '6.283185307179586';
      final named = await _sample(
        ParametricSeries(
          xExpression: 'sin(u)',
          yExpression: 'cos(u)',
          variable: 'u',
          tMin: '0',
          tMax: fullTurn,
        ),
      );
      final canonical = await _sample(
        ParametricSeries(
          xExpression: 'sin(t)',
          yExpression: 'cos(t)',
          tMin: '0',
          tMax: fullTurn,
        ),
      );
      final namedPoints = named.curve.points.where((p) => p.valid).toList();
      final canonicalPoints = canonical.curve.points
          .where((p) => p.valid)
          .toList();
      expect(namedPoints.length, greaterThan(10));
      expect(namedPoints.length, canonicalPoints.length);
      for (var i = 0; i < namedPoints.length; i++) {
        expect(namedPoints[i].x, closeTo(canonicalPoints[i].x, 1e-9));
        expect(namedPoints[i].y, closeTo(canonicalPoints[i].y, 1e-9));
      }
      for (final p in namedPoints) {
        expect(p.x.abs(), lessThan(1.0001));
        expect(p.y.abs(), lessThan(1.0001));
      }
    });

    test('identifier-bounded rewrite leaves longer names untouched', () async {
      final curve = await _sample(
        ParametricSeries(
          xExpression: 'u + user',
          yExpression: 'u/2',
          variable: 'u',
          tMin: '0',
          tMax: '2',
        ),
        parameters: const {'user': 10},
      );
      final points = curve.curve.points.where((p) => p.valid).toList();
      expect(points, isNotEmpty);
      // The sweep contributes 0..2; the named parameter stays bound at 10.
      expect(points.first.x, closeTo(10.0, 1e-9));
      expect(points.last.x, closeTo(12.0, 1e-9));
    });
    test('custom name works in domain predicates', () async {
      final curve = await _sample(
        ParametricSeries(
          xExpression: 'u',
          yExpression: 'u/2',
          variable: 'u',
          tMin: '0',
          tMax: '2',
          domainPredicate: 'u < 1',
        ),
      );
      final points = curve.curve.points.where((p) => p.valid).toList();
      expect(points, isNotEmpty);
      expect(points.every((p) => p.x < 1), isTrue);
    });
  });
}
