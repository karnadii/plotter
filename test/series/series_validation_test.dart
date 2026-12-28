import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/validators.dart';

/// Series-validation contracts.
///
/// Every check below is a runtime `throw`, so each test is meaningful in
/// release mode too — no assert-dependent expectations.
void main() {
  group('shared validators', () {
    test('requireFinite accepts finite, rejects NaN/Inf', () {
      expect(() => requireFinite(1.0, 'v'), returnsNormally);
      expect(() => requireFinite(double.nan, 'v'), throwsArgumentError);
      expect(() => requireFinite(double.infinity, 'v'), throwsArgumentError);
    });

    test('requirePositive accepts positive, rejects zero/negative/NaN', () {
      expect(() => requirePositive(2.0, 'v'), returnsNormally);
      expect(() => requirePositive(20, 'v'), returnsNormally);
      expect(() => requirePositive(0, 'v'), throwsArgumentError);
      expect(() => requirePositive(-1.0, 'v'), throwsArgumentError);
      expect(() => requirePositive(double.nan, 'v'), throwsArgumentError);
      expect(() => requirePositive(double.infinity, 'v'), throwsArgumentError);
    });

    test('requireRange01 accepts [0,1], rejects outside/NaN', () {
      expect(() => requireRange01(0.0, 'v'), returnsNormally);
      expect(() => requireRange01(1.0, 'v'), returnsNormally);
      expect(() => requireRange01(0.5, 'v'), returnsNormally);
      expect(() => requireRange01(-0.1, 'v'), throwsArgumentError);
      expect(() => requireRange01(1.1, 'v'), throwsArgumentError);
      expect(() => requireRange01(double.nan, 'v'), throwsArgumentError);
    });

    test('validateGridResolution passes null through, bounds-checks', () {
      expect(validateGridResolution(null), isNull);
      expect(validateGridResolution(10), 10);
      expect(validateGridResolution(600), 600);
      expect(validateGridResolution(300), 300);
      expect(() => validateGridResolution(9), throwsArgumentError);
      expect(() => validateGridResolution(601), throwsArgumentError);
    });
  });

  test('values that cannot be drawn are refused right away', () {
    const box = BoxPlotItem(
      position: 1,
      min: 0,
      q1: 1,
      median: 2,
      q3: 3,
      max: 4,
    );
    final cases = <String, Object Function()>{
      'boxWidth': () => BoxPlotSeries(boxes: const [box], boxWidth: 0),
      'outliers': () => BoxPlotItem.checked(
        position: 1,
        min: 0,
        q1: 1,
        median: 2,
        q3: 3,
        max: 4,
        outliers: const [double.nan],
      ),
      'stackSpacing': () => DotPlotSeries(dots: const [], stackSpacing: 0),
      'dot.value': () => DotPlotSeries(
        dots: const [DotPlotItem(value: double.infinity, stack: 0)],
      ),
      'levels': () => ContourSeries(expression: 'x*y', levels: const []),
      'variable': () =>
          ParametricSeries(xExpression: 'u', yExpression: 'u', variable: '2u'),
      'magnitudeColors': () => VectorFieldSeries(
        dxExpression: '1',
        dyExpression: '1',
        magnitudeColors: const [],
      ),
    };
    for (final MapEntry(key: name, value: build) in cases.entries) {
      expect(
        build,
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', name)),
        reason: name,
      );
    }
  });

  group('resolution dedup', () {
    test('ImplicitSeries rejects out-of-range override', () {
      expect(
        () => ImplicitSeries(expression: 'x', resolution: 9),
        throwsArgumentError,
      );
      expect(
        () => ImplicitSeries(expression: 'x', resolution: 601),
        throwsArgumentError,
      );
      expect(
        () => ImplicitSeries(expression: 'x', resolution: 300),
        returnsNormally,
      );
      expect(() => ImplicitSeries(expression: 'x'), returnsNormally);
    });

    test('ContourSeries rejects out-of-range override', () {
      expect(
        () => ContourSeries(expression: 'x', resolution: 9),
        throwsArgumentError,
      );
      expect(
        () => ContourSeries(expression: 'x', resolution: 601),
        throwsArgumentError,
      );
      expect(
        () => ContourSeries(expression: 'x', resolution: 300),
        returnsNormally,
      );
    });
  });

  group('BarChartSeries barWidth', () {
    BarChartSeries build(double barWidth) =>
        BarChartSeries(bars: const [], barWidth: barWidth);

    test('rejects > 1 to match the (0, 1] doc', () {
      expect(() => build(1.5), throwsArgumentError);
      expect(() => build(2.0), throwsArgumentError);
    });

    test('keeps rejecting non-positive and non-finite', () {
      expect(() => build(0), throwsArgumentError);
      expect(() => build(-0.5), throwsArgumentError);
      expect(() => build(double.nan), throwsArgumentError);
      expect(() => build(double.infinity), throwsArgumentError);
    });

    test('accepts the (0, 1] range', () {
      expect(() => build(0.8), returnsNormally);
      expect(() => build(1.0), returnsNormally);
    });
  });

  group('numeric default labels', () {});

  group('TextSeries label honors substitutions', () {
    test('defaultLabel returns resolvedText', () {
      final s = TextSeries(
        text: r'a = ${a}',
        position: PlotPoint('0', '0'),
        substitutions: const {'a': 2.0},
      );
      expect(s.defaultLabel(0), s.resolvedText());
      expect(s.defaultLabel(0), 'a = 2');
    });
  });

  group('PlotAreaFill validation + copyWith', () {
    test('rejects non-finite baseline', () {
      expect(() => PlotAreaFill(baseline: double.nan), throwsArgumentError);
      expect(
        () => PlotAreaFill(baseline: double.infinity),
        throwsArgumentError,
      );
    });

    test('rejects fillOpacity outside [0, 1]', () {
      expect(() => PlotAreaFill(fillOpacity: -0.1), throwsArgumentError);
      expect(() => PlotAreaFill(fillOpacity: 1.1), throwsArgumentError);
      expect(() => PlotAreaFill(fillOpacity: double.nan), throwsArgumentError);
    });

    test('accepts boundary values', () {
      expect(
        () => PlotAreaFill(baseline: 1.0, fillOpacity: 0.0),
        returnsNormally,
      );
      expect(() => PlotAreaFill(fillOpacity: 1.0), returnsNormally);
    });

    test('copyWith overrides selected fields', () {
      final a = PlotAreaFill(baseline: 0.0, fillOpacity: 0.3);
      final b = a.copyWith(baseline: 2.0);
      expect(b.baseline, 2.0);
      expect(b.fillOpacity, 0.3);
      expect(b.fillColor, isNull);
      final c = a.copyWith(fillColor: Colors.red, fillOpacity: 0.5);
      expect(c.fillColor, Colors.red);
      expect(c.fillOpacity, 0.5);
      expect(c.baseline, 0.0);
    });
  });

  group('VectorItem validation', () {
    test('VectorItem.at rejects non-finite components', () {
      expect(
        () => VectorItem.at(x: double.nan, y: 0, dx: 1, dy: 0),
        throwsArgumentError,
      );
      expect(
        () => VectorItem.at(x: 0, y: 0, dx: 1, dy: double.infinity),
        throwsArgumentError,
      );
      expect(
        () => VectorItem.at(x: 0, y: double.negativeInfinity, dx: 1, dy: 0),
        throwsArgumentError,
      );
      expect(() => VectorItem.at(x: 0, y: 0, dx: 1, dy: 0), returnsNormally);
    });

    test('VectorItem rejects blank or non-finite literal inputs', () {
      expect(
        () => VectorItem(origin: PlotPoint.zero, dx: '', dy: '1'),
        throwsArgumentError,
      );
      expect(
        () => VectorItem(origin: PlotPoint.zero, dx: '1', dy: '   '),
        throwsArgumentError,
      );
      expect(
        () => VectorItem(origin: PlotPoint.zero, dx: 'NaN', dy: '1'),
        throwsArgumentError,
      );
      expect(
        () => VectorItem(origin: PlotPoint.zero, dx: '1', dy: 'Infinity'),
        throwsArgumentError,
      );
      expect(
        () => VectorItem(
          origin: const PlotPoint.at(double.nan, 0),
          dx: '1',
          dy: '1',
        ),
        throwsArgumentError,
      );
    });

    test(
      'VectorItem accepts symbolic expressions and re-validates on copyWith',
      () {
        final v = VectorItem(
          origin: const PlotPoint('a', 'b'),
          dx: '2*a',
          dy: 'b + 1',
        );
        expect(v.dxLiteral, isNull);
        expect(v.dyLiteral, isNull);
        expect(v.literalDelta, isNull);

        final updated = v.copyWith(dx: '3.5', dy: '-1.5');
        expect(updated.dxLiteral, 3.5);
        expect(updated.dyLiteral, -1.5);
        expect(updated.literalDelta, const Offset(3.5, -1.5));

        expect(() => v.copyWith(dx: ''), throwsArgumentError);
        expect(() => v.copyWith(dy: 'NaN'), throwsArgumentError);
      },
    );

    test('VectorSeries ctor accepts finite and symbolic vectors', () {
      expect(
        () => VectorSeries(
          vectors: [
            VectorItem.at(x: 0, y: 0, dx: 1, dy: 0),
            VectorItem(origin: const PlotPoint('a', 'b'), dx: 'a', dy: 'b'),
          ],
        ),
        returnsNormally,
      );
    });
  });

  group('DataSeries', () {
    test('takes a missing value but no infinite one', () {
      expect(
        () =>
            DataSeries(data: [const Offset(0, 0), const Offset(double.nan, 1)]),
        returnsNormally,
      );
      expect(
        () => DataSeries(data: [const Offset(0, double.infinity)]),
        throwsArgumentError,
      );
      expect(
        () => DataSeries(data: [const Offset(0, 0), const Offset(1, 1)]),
        returnsNormally,
      );
    });
  });

  group('ImageSeries/TextSeries runtime throws mirror asserts', () {
    // Debug builds hit the assert first; release builds hit the
    // ArgumentError below it (as ImplicitSeries does). Either way
    // the misuse is loud in every build mode.
    final loud = throwsA(anyOf(isA<AssertionError>(), isA<ArgumentError>()));

    test('ImageSeries rejects invalid geometry', () {
      expect(
        () => ImageSeries(center: PlotPoint.at(0, 0), width: 0, height: 1),
        loud,
      );
      expect(
        () => ImageSeries(center: PlotPoint.at(0, 0), width: -1, height: 1),
        loud,
      );
      expect(
        () => ImageSeries(center: PlotPoint.at(0, 0), width: 1, height: 0),
        loud,
      );
      expect(
        () => ImageSeries(
          center: PlotPoint.at(0, 0),
          width: 1,
          height: 1,
          opacity: 2,
        ),
        loud,
      );
      expect(
        () => ImageSeries(
          center: PlotPoint.at(0, 0),
          width: 1,
          height: 1,
          rotation: double.nan,
        ),
        loud,
      );
      expect(
        () => ImageSeries(center: PlotPoint.at(0, 0), width: 1, height: 1),
        returnsNormally,
      );
    });

    test('TextSeries rejects invalid font/offset/rotation', () {
      TextSeries build({
        double fontSize = 14,
        Offset offset = Offset.zero,
        double rotation = 0,
      }) => TextSeries(
        text: 'a',
        position: PlotPoint('0', '0'),
        fontSize: fontSize,
        offset: offset,
        rotation: rotation,
      );
      expect(() => build(fontSize: 0), loud);
      expect(() => build(fontSize: double.nan), loud);
      expect(() => build(offset: const Offset(double.nan, 0)), loud);
      expect(() => build(rotation: double.infinity), loud);
      expect(() => build(), returnsNormally);
    });
  });

  group('PolarSeries.points finite check', () {
    test('rejects non-finite points', () {
      expect(
        () => PolarSeries.points(
          points: [const Point(0.0, 1.0), Point(double.nan, 1.0)],
        ),
        throwsArgumentError,
      );
      expect(
        () => PolarSeries.points(points: [const Point(0.0, 1.0)]),
        returnsNormally,
      );
    });
  });

  group('PointSeries empty expressions', () {
    test('rejects empty x/y expressions', () {
      expect(
        () => PointSeries(position: PlotPoint('', '1')),
        throwsArgumentError,
      );
      expect(
        () => PointSeries(position: PlotPoint('1', '')),
        throwsArgumentError,
      );
      expect(() => PointSeries(position: PlotPoint('1', '2')), returnsNormally);
    });
  });

  group('defensive copies', () {
    test('SeriesStyle.copyWith copies dashPattern', () {
      final pattern = [4.0, 2.0];
      const base = SeriesStyle();
      final copy = base.copyWith(dashPattern: pattern);
      pattern.add(9.0);
      expect(copy.dashPattern, [4.0, 2.0]);
    });

    test('SeriesStyle.copyWith copies listColors', () {
      final colors = [Colors.red];
      const base = SeriesStyle();
      final copy = base.copyWith(listColors: colors);
      colors.add(Colors.blue);
      expect(copy.listColors, [Colors.red]);
    });

    test('PlotSeries shortcut dashPattern is copied, not aliased', () {
      final pattern = [4.0, 2.0];
      final s = PointSeries(
        position: PlotPoint('1', '2'),
        dashPattern: pattern,
      );
      pattern.add(9.0);
      expect(s.style!.dashPattern, [4.0, 2.0]);
    });
  });

  group('R2-R5 shared-validator parity', () {
    test('SlopeFieldSeries keeps density/width/opacity contracts', () {
      expect(
        () => SlopeFieldSeries(expression: 'y', resolution: 0),
        throwsArgumentError,
      );
      expect(
        () => SlopeFieldSeries(expression: 'y', trajectoryWidth: -1),
        throwsArgumentError,
      );
      expect(
        () => SlopeFieldSeries(expression: 'y', fieldOpacity: 1.5),
        throwsArgumentError,
      );
      expect(
        () => SlopeFieldSeries(
          expression: 'y',
          resolution: 20,
          fieldOpacity: 0.4,
          fieldLineWidth: 1.0,
        ),
        returnsNormally,
      );
    });

    test('VectorFieldSeries keeps density/magnitude contracts', () {
      expect(
        () => VectorFieldSeries(
          dxExpression: 'x',
          dyExpression: 'y',
          resolution: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => VectorFieldSeries(
          dxExpression: 'x',
          dyExpression: 'y',
          minMagnitude: double.nan,
        ),
        throwsArgumentError,
      );
      expect(
        () => VectorFieldSeries(dxExpression: 'x', dyExpression: 'y'),
        returnsNormally,
      );
    });

    test('ContourSeries keeps target/fill/expression contracts', () {
      expect(
        () => ContourSeries(expression: 'x', levels: const [double.nan]),
        throwsArgumentError,
      );
      expect(
        () => ContourSeries(expression: 'x', fillOpacity: 2.0),
        throwsArgumentError,
      );
      expect(() => ContourSeries(expression: ''), throwsArgumentError);
      expect(
        () => ContourSeries(expression: 'x', levels: const [0.0]),
        returnsNormally,
      );
    });

    test('NumberLineSeries.fromBounds keeps finite contract', () {
      expect(
        () => NumberLineSeries.fromBounds(min: double.nan),
        throwsArgumentError,
      );
      expect(
        () => NumberLineSeries.fromBounds(min: 0, max: 1),
        returnsNormally,
      );
    });
  });
}
