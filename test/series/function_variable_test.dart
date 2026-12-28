import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('FunctionSeries.variable', () {
    test('defaults to x', () {
      expect(FunctionSeries(expression: 'x').variable, 'x');
      expect(FunctionSeries.family(expressions: ['u']).variable, 'x');
    });

    test('round-trips through both constructors', () {
      expect(FunctionSeries(expression: 'u', variable: 'u').variable, 'u');
      expect(
        FunctionSeries.family(expressions: ['u'], variable: 'u').variable,
        'u',
      );
    });

    test('participates in structural equality', () {
      final a = FunctionSeries(expression: 'u');
      final b = FunctionSeries(expression: 'u', variable: 'u');
      expect(a, isNot(equals(b)));
      expect(FunctionSeries(expression: 'u', variable: 'u'), equals(b));
    });
  });

  test('the curve runs along the chosen variable', () async {
    Future<List<double>> values(
      FunctionSeries series, [
      Map<String, double> parameters = const {},
    ]) async {
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: ResolvedConfig(viewport: const ViewportSpec.square(10)),
          panZoom: const PanZoom(),
          size: const Size(200, 200),
          parameters: PlotParameters(parameters),
          revision: 1,
        ),
      );
      return [
        for (final sampled in frame.series)
          for (final p in (sampled as SampledCurveSeries).curve.points)
            if (p.valid) p.y,
      ];
    }

    final expected = await values(
      FunctionSeries(expression: 'sin(x)', domainPredicate: 'x > 1'),
    );
    expect(expected, isNotEmpty);
    expect(
      await values(
        FunctionSeries(
          expression: 'sin(u)',
          domainPredicate: 'u > 1',
          variable: 'u',
        ),
      ),
      expected,
    );
    final family = await values(
      FunctionSeries.family(
        expressions: const ['sin(u)', '5'],
        domainPredicate: 'u > 1',
        variable: 'u',
      ),
    );
    expect(family.take(expected.length), expected);
    expect(family.last, 5);
    // A plot parameter with the name of another curve's variable is fixed.
    expect((await values(FunctionSeries(expression: 't'), {'t': 3})).toSet(), {
      3,
    });
    expect(
      (await values(FunctionSeries(expression: 't', variable: 't'), {
        't': 3,
      })).toSet().length,
      greaterThan(2),
    );
  });

  group('FunctionSeries.defaultLabel', () {
    test('single expression uses the expression', () {
      expect(FunctionSeries(expression: 'x^2').defaultLabel(0), 'x^2');
    });

    test('expanded curves stay identifiable per index', () {
      final series = FunctionSeries.family(expressions: ['u', 'u^2']);
      expect(series.defaultLabel(0), 'u');
      expect(series.defaultLabel(1), 'u^2');
    });

    test('an index past the family has no expression', () {
      expect(FunctionSeries(expression: 'x').defaultLabel(4), 'x');
      expect(
        FunctionSeries.family(expressions: const ['u', 'u^2']).defaultLabel(7),
        isNull,
      );
    });
  });
}
