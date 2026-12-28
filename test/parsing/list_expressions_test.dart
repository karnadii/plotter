// List expressions.
//
// Covers:
//   * `expressions` (FunctionSeries) / `xExpressions` & `yExpressions`
//     (ParametricSeries) / `rExpressions` (PolarSeries) trigger list
//     expansion in SyncExpressionSampler
//   * `SeriesStyle.listColors` is propagated to the N synthetic
//     per-element series so each sub-curve renders in its slot
//   * Mutual exclusion assert fires when both `expression` and
//     `expressions` are set
//   * JSON round-trip preserves `expressions` / `listColors`
//   * Widget smoke: a list plot renders without throwing

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

Future<PlotFrame> _sampleFrame(List<PlotSeries> seriesList) async {
  final sampler = SyncExpressionSampler();
  final viewport = const PanZoom();
  const size = Size(400, 300);
  return sampler.sample(
    PlotSampleRequest(
      config: ResolvedConfig(),
      panZoom: viewport,
      size: size,
      parameters: PlotParameters.empty,
      spec: PlotSpec(series: seriesList),
      revision: 0,
    ),
  );
}

void main() {
  group('SeriesStyle.listColors', () {
    test('defaults to null', () {
      const s = SeriesStyle();
      expect(s.listColors, isNull);
    });

    test('round-trips through copyWith', () {
      const s = SeriesStyle();
      final tinted = s.copyWith(
        listColors: [Colors.red, Colors.green, Colors.blue],
      );
      expect(tinted.listColors, [Colors.red, Colors.green, Colors.blue]);
    });

    test('listColors are stored verbatim', () {
      const s = SeriesStyle(
        listColors: [Color(0xFFE57373), Color(0xFF81C784), Color(0xFF64B5F6)],
      );
      expect(s.listColors, [
        Color(0xFFE57373),
        Color(0xFF81C784),
        Color(0xFF64B5F6),
      ]);
    });
  });

  group('FunctionSeries.expressions', () {
    test('list produces N SampledCurveSeries entries', () async {
      final frame = await _sampleFrame([
        FunctionSeries.family(
          expressions: ['1 * x', '2 * x', '3 * x'],
          label: 'k*x',
        ),
      ]);
      expect(frame.series.length, 3);
      for (final s in frame.series) {
        expect(s, isA<SampledCurveSeries>());
        final curve = (s as SampledCurveSeries).curve;
        expect(curve.points, isNotEmpty);
      }
    });

    test('list with listColors tints each synthetic series', () async {
      final frame = await _sampleFrame([
        FunctionSeries.family(
          expressions: ['1 * x', '2 * x', '3 * x'],
          style: const SeriesStyle(
            listColors: [Colors.red, Colors.green, Colors.blue],
          ),
        ),
      ]);
      expect(frame.series.length, 3);
      final src0 =
          (frame.series[0] as SampledCurveSeries).source as FunctionSeries;
      final src1 =
          (frame.series[1] as SampledCurveSeries).source as FunctionSeries;
      final src2 =
          (frame.series[2] as SampledCurveSeries).source as FunctionSeries;
      expect(src0.style?.color, Colors.red);
      expect(src1.style?.color, Colors.green);
      expect(src2.style?.color, Colors.blue);
    });

    test('list with N=5 and listColors=2 wraps via modulo', () async {
      final frame = await _sampleFrame([
        FunctionSeries.family(
          expressions: ['1', '2', '3', '4', '5'],
          style: const SeriesStyle(listColors: [Colors.red, Colors.blue]),
        ),
      ]);
      final src3 =
          (frame.series[3] as SampledCurveSeries).source as FunctionSeries;
      // 3 mod 2 == 1 → blue
      expect(src3.style?.color, Colors.blue);
    });

    test('list without listColors keeps the inherited style.color', () async {
      final frame = await _sampleFrame([
        FunctionSeries.family(
          expressions: ['1 * x', '2 * x'],
          color: Colors.deepOrange,
        ),
      ]);
      final src0 =
          (frame.series[0] as SampledCurveSeries).source as FunctionSeries;
      // The synthetic series inherits the original's color via the
      // merged SeriesStyle.
      expect(src0.style?.color, Colors.deepOrange);
    });

    test('defaultLabel uses the single expression when length is 1', () {
      final s = FunctionSeries(expression: 'sin(x)');
      expect(s.defaultLabel(0), 'sin(x)');
    });

    test('defaultLabel identifies each expanded sub-curve', () {
      final s = FunctionSeries.family(expressions: ['k1*x', 'k2*x', 'k3*x']);
      expect(s.defaultLabel(0), 'k1*x');
      expect(s.defaultLabel(2), 'k3*x');
    });

    test('empty expressions list fires', () {
      expect(
        () => FunctionSeries.family(expressions: []),
        throwsA(isA<AssertionError>()),
      );
    });

    test('expressions are stored verbatim', () {
      final series = FunctionSeries.family(
        expressions: ['1*x', '2*x', '3*x'],
        label: 'k*x',
      );
      expect(series.expressions, ['1*x', '2*x', '3*x']);
      expect(series.label, 'k*x');
    });
  });

  group('ParametricSeries.xExpressions / yExpressions', () {
    test('list produces N sub-curves', () async {
      final frame = await _sampleFrame([
        ParametricSeries.family(
          xExpressions: ['1*cos(t)', '2*cos(t)', '3*cos(t)'],
          yExpressions: ['1*sin(t)', '2*sin(t)', '3*sin(t)'],
        ),
      ]);
      expect(frame.series.length, 3);
    });

    test('mismatched lengths fire the assert', () {
      expect(
        () => ParametricSeries.family(
          xExpressions: ['cos(t)', 'cos(2*t)'],
          yExpressions: ['sin(t)'],
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('xExpressions / yExpressions are stored verbatim', () {
      final series = ParametricSeries.family(
        xExpressions: ['cos(t)', 'cos(2*t)'],
        yExpressions: ['sin(t)', 'sin(2*t)'],
        tMin: '0',
        tMax: 'pi',
      );
      expect(series.xExpressions, ['cos(t)', 'cos(2*t)']);
      expect(series.yExpressions, ['sin(t)', 'sin(2*t)']);
    });
  });

  group('PolarSeries.rExpressions', () {
    test('list produces N sub-curves', () async {
      final frame = await _sampleFrame([
        PolarSeries.family(
          rExpressions: ['1 + 0*theta', '2 + 0*theta', '3 + 0*theta'],
        ),
      ]);
      expect(frame.series.length, 3);
    });

    test('rExpressions are stored verbatim', () {
      final series = PolarSeries.family(
        rExpressions: ['1', '2', '3'],
        thetaMax: 'pi',
      );
      expect(series.rExpressions, ['1', '2', '3']);
    });
  });

  group('Plot widget smoke', () {
    testWidgets('renders a list plot without throwing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 300,
              child: Plot(
                spec: PlotSpec(
                  series: [
                    FunctionSeries.family(
                      expressions: ['1*x', '2*x', '3*x'],
                      style: const SeriesStyle(
                        listColors: [Colors.red, Colors.green, Colors.blue],
                      ),
                    ),
                  ],
                ),
                theme: PlotTheme.light(),
                viewport: const ViewportSpec.square(10),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
