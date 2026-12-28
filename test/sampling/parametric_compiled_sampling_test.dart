import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// A parser that deliberately routes the compiled hook back through the
/// per-point lane, so a sampled curve can be compared against the fast path.
class _ScalarParser extends MathParser {
  @override
  List<double> evaluateMany(
    String expression,
    List<double> xs, [
    Map<String, double> parameters = const {},
  ]) => [for (final x in xs) evaluate(expression, x, parameters)];
}

void main() {
  Future<SampledCurveSeries> sampleParametric(
    ExpressionParser parser, {
    required List<ParametricSeries> series,
    Map<String, double> parameters = const {},
    ui.Size size = const ui.Size(640, 480),
    PanZoom panZoom = const PanZoom(),
  }) async {
    final frame = await SyncExpressionSampler(parser: parser).sample(
      PlotSampleRequest(
        spec: PlotSpec(series: series),
        config: ResolvedConfig(theme: PlotTheme.light()),
        panZoom: panZoom,
        size: size,
        revision: 1,
        parameters: PlotParameters(parameters),
      ),
    );
    return frame.series.single as SampledCurveSeries;
  }

  Future<SampledCurveSeries> samplePolar(
    ExpressionParser parser, {
    required PolarSeries series,
    Map<String, double> parameters = const {},
    ui.Size size = const ui.Size(640, 480),
  }) async {
    final frame = await SyncExpressionSampler(parser: parser).sample(
      PlotSampleRequest(
        spec: PlotSpec(series: [series]),
        config: ResolvedConfig(theme: PlotTheme.light()),
        panZoom: const PanZoom(),
        size: size,
        revision: 1,
        parameters: PlotParameters(parameters),
      ),
    );
    return frame.series.single as SampledCurveSeries;
  }

  void expectSameCurve(SampledCurveSeries a, SampledCurveSeries b) {
    expect(a.curve.points.length, b.curve.points.length);
    expect(a.curve.segmentStarts, b.curve.segmentStarts);
    for (var i = 0; i < a.curve.points.length; i++) {
      final x = a.curve.points[i];
      final y = b.curve.points[i];
      expect(x.valid, y.valid, reason: 'valid flag diverged at $i');
      if (!x.valid) continue;
      expect(x.x, closeTo(y.x, 1e-9), reason: 'x diverged at $i');
      expect(x.y, closeTo(y.y, 1e-9), reason: 'y diverged at $i');
    }
  }

  group('compiled parametric sampling', () {
    test('base sweep and refinement match the scalar per-point lane', () async {
      final series = [
        ParametricSeries(
          xExpression: 'r*cos(3*t + phase)',
          yExpression: 'r*sin(4*t - spin)',
          tMin: '0',
          tMax: '4 * pi',
        ),
      ];
      final params = {'r': 1.1, 'phase': 0.73, 'spin': 1.29};
      final fast = await sampleParametric(
        MathParser(),
        series: series,
        parameters: params,
      );
      final scalar = await sampleParametric(
        _ScalarParser(),
        series: series,
        parameters: params,
      );
      expectSameCurve(fast, scalar);
    });

    test(
      'stays equivalent under a zoomed viewport that forces refinement',
      () async {
        const viewport = PanZoom(panX: 0.4, panY: -0.3, zoom: 12.0);
        final series = [
          ParametricSeries(
            xExpression: 'cos(t) + 0.3*cos(9*t + phase)',
            yExpression: 'sin(t) + 0.3*sin(9*t + spin)',
            tMin: '0',
            tMax: '2 * pi',
          ),
        ];
        final params = {'phase': 0.31, 'spin': 2.02};
        final fast = await sampleParametric(
          MathParser(),
          series: series,
          parameters: params,
          panZoom: viewport,
        );
        final scalar = await sampleParametric(
          _ScalarParser(),
          series: series,
          parameters: params,
          panZoom: viewport,
        );
        expectSameCurve(fast, scalar);
      },
    );

    test('quadratic bound skips refinement only for resolved curves', () async {
      final series = [
        ParametricSeries(
          xExpression: 'cos(t + phase)',
          yExpression: 'sin(t + phase)',
          tMin: '0',
          tMax: '4 * pi',
        ),
      ];
      final params = {'phase': 0.42};
      final resolved = await sampleParametric(
        MathParser(),
        series: series,
        parameters: params,
      );
      // A curve with sharp cusps has large second differences, so the
      // quadratic bound does not hold and refinement must densify it.
      final cusped = await sampleParametric(
        MathParser(),
        series: [
          ParametricSeries(
            xExpression: '2*t/(2*pi) - 1',
            yExpression: 'abs(sin(20.5*t))',
            tMin: '0',
            tMax: '2 * pi',
          ),
        ],
      );
      // A dense smooth sweep is locally quadratic: no midpoint can depart
      // from its chord by the refinement threshold, so nothing is inserted.
      expect(resolved.curve.points.length, lessThanOrEqualTo(2402));
      // The cusped curve still exercises the refinement path: its base
      // sweep is 1281 points and the cusps force extra midpoints.
      expect(cusped.curve.points.length, greaterThan(1281));
    });

    test('animated parameters rotate the sampled curve', () async {
      ParametricSeries curve(double phase) => ParametricSeries(
        xExpression: 'cos(t + phase)',
        yExpression: 'sin(t + phase)',
        tMin: '0',
        tMax: '2 * pi',
      );
      final atZero = await sampleParametric(
        MathParser(),
        series: [curve(0)],
        parameters: {'phase': 0},
      );
      final atQuarter = await sampleParametric(
        MathParser(),
        series: [curve(0)],
        parameters: {'phase': 1.5707963267948966},
      );
      final firstAtZero = atZero.curve.points.firstWhere((p) => p.valid);
      final firstAtQuarter = atQuarter.curve.points.firstWhere((p) => p.valid);
      expect(firstAtZero.x, closeTo(firstAtQuarter.y, 1e-9));
      expect(firstAtZero.y, closeTo(-firstAtQuarter.x, 1e-9));
    });

    test('domain predicates keep the scalar lane and still clip', () async {
      final curve = await sampleParametric(
        MathParser(),
        series: [
          ParametricSeries(
            xExpression: 't',
            yExpression: 't',
            tMin: '0',
            tMax: '4',
            domainPredicate: 't > 2',
          ),
        ],
      );
      final valid = curve.curve.points.where((p) => p.valid).toList();
      expect(valid, isNotEmpty);
      expect(valid.every((p) => p.x > 2), isTrue);
    });
  });

  group('compiled polar sampling', () {
    test('base sweep and refinement match the scalar per-point lane', () async {
      final series = PolarSeries(
        rExpression: '0.6 + 0.35*cos(11*theta + phase)',
        thetaMax: '6 * 3.141592653589793',
      );
      final params = {'phase': 0.91};
      final fast = await samplePolar(
        MathParser(),
        series: series,
        parameters: params,
      );
      final scalar = await samplePolar(
        _ScalarParser(),
        series: series,
        parameters: params,
      );
      expectSameCurve(fast, scalar);
    });
  });
}
