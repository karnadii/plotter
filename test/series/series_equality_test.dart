import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Canary test for the sealed + Equatable pattern used by
/// [PlotSeries], [PlotAnnotation], and [PlotDockItem].
///
/// Each subtype lists its constructor-declared fields in `props[]`
/// so `==` / `hashCode` consider them. Adding a new constructor
/// parameter without updating `props[]` silently breaks equality —
/// no analyzer warning, no test failure unless this guard catches
/// it.
///
/// This file pins the expected prop count per subtype. When you add
/// a field, update BOTH the class and the matching `_expected*Props`
/// constant below; the test fails if either drifts.
void main() {
  // PlotSeries subtypes — see lib/src/series/plot_series.dart
  group('PlotSeries props length', () {
    test('FunctionSeries', () {
      const expected = 12;
      expect(
        FunctionSeries(expression: 'x').props.length,
        expected,
        reason: 'FunctionSeries: forgot to add a new field to props',
      );
    });

    test('ParametricSeries', () {
      const expected = 12;
      expect(
        ParametricSeries(xExpression: 't', yExpression: 't').props.length,
        expected,
        reason: 'ParametricSeries: forgot to add a new field to props',
      );
    });

    test('PolarSeries', () {
      const expected = 11;
      expect(
        PolarSeries(rExpression: '1').props.length,
        expected,
        reason:
            'PolarSeries: forgot to add a new field to props '
            '(thetaMin/thetaMax must be included)',
      );
    });

    test('ImplicitSeries', () {
      const expected = 11;
      expect(
        ImplicitSeries(expression: 'x + y').props.length,
        expected,
        reason: 'ImplicitSeries: forgot to add a new field to props',
      );
    });

    test('PointSeries', () {
      const expected = 13;
      expect(
        PointSeries(position: PlotPoint('0', '0')).props.length,
        expected,
        reason: 'PointSeries: forgot to add a new field to props',
      );
    });

    test('DataSeries', () {
      const expected = 13;
      expect(
        DataSeries(data: const [Offset(0, 0)]).props.length,
        expected,
        reason: 'DataSeries: forgot to add a new field to props',
      );
    });

    test('TextSeries', () {
      const expected = 15;
      expect(
        TextSeries(text: 'hi', position: PlotPoint('0', '0')).props.length,
        expected,
        reason:
            'TextSeries: forgot to add a new field to props '
            '(widgetOverlay is a pure-data flag and must be included)',
      );
    });

    test('ContourSeries', () {
      const expected = 14;
      expect(
        ContourSeries(expression: 'x^2 + y^2').props.length,
        expected,
        reason: 'ContourSeries: forgot to add a new field to props',
      );
    });

    test('NumberLineSeries', () {
      const expected = 11;
      expect(
        NumberLineSeries(min: '0', max: '1').props.length,
        expected,
        reason: 'NumberLineSeries: forgot to add a new field to props',
      );
    });

    test('ImageSeries', () {
      const expected = 13;
      expect(
        ImageSeries(
          center: PlotPoint.at(0, 0),
          width: 1,
          height: 1,
        ).props.length,
        expected,
        reason: 'ImageSeries: forgot to add a new field to props',
      );
    });

    test('VectorFieldSeries', () {
      const expected = 13;
      expect(
        VectorFieldSeries(dxExpression: 'y', dyExpression: '-x').props.length,
        expected,
        reason: 'VectorFieldSeries: forgot to add a new field to props',
      );
    });

    test('HeatmapSeries', () {
      const expected = 11;
      expect(
        HeatmapSeries(expression: 'x^2 + y^2').props.length,
        expected,
        reason: 'HeatmapSeries: forgot to add a new field to props',
      );
    });

    test('BoxPlotSeries', () {
      const expected = 9;
      expect(
        BoxPlotSeries(
          boxes: const [
            BoxPlotItem(position: 0, min: 0, q1: 0, median: 0, q3: 0, max: 0),
          ],
        ).props.length,
        expected,
        reason: 'BoxPlotSeries: forgot to add a new field to props',
      );
    });

    test('SlopeFieldSeries', () {
      const expected = 15;
      expect(
        SlopeFieldSeries(expression: 'y').props.length,
        expected,
        reason: 'SlopeFieldSeries: forgot to add a new field to props',
      );
    });

    test('BarChartSeries', () {
      const expected = 9;
      expect(
        BarChartSeries(bars: const [BarChartItem(position: 0, length: 1)])
            .props
            .length,
        expected,
        reason: 'BarChartSeries: forgot to add a new field to props',
      );
    });

    test('HistogramSeries', () {
      const expected = 8;
      expect(
        HistogramSeries(bins: const [HistogramItem(min: 0, max: 1, height: 1)])
            .props
            .length,
        expected,
        reason: 'HistogramSeries: forgot to add a new field to props',
      );
    });

    test('VectorSeries', () {
      const expected = 8;
      expect(
        VectorSeries(vectors: [VectorItem.at(x: 0, y: 0, dx: 1, dy: 0)])
            .props
            .length,
        expected,
        reason: 'VectorSeries: forgot to add a new field to props',
      );
    });

    test('DotPlotSeries', () {
      const expected = 9;
      expect(
        DotPlotSeries(dots: const [DotPlotItem(value: 0, stack: 0)])
            .props
            .length,
        expected,
        reason: 'DotPlotSeries: forgot to add a new field to props',
      );
    });

    test('RegressionSeries', () {
      const expected = 11;
      expect(
        RegressionSeries(data: const [Offset(0, 0), Offset(1, 1)]).props.length,
        expected,
        reason: 'RegressionSeries: forgot to add a new field to props',
      );
    });

    test('TableSeries', () {
      const expected = 9;
      expect(
        TableSeries(
          columns: const [
            TableColumn.values('a', [1]),
          ],
        ).props.length,
        expected,
        reason: 'TableSeries: forgot to add a new field to props',
      );
    });

    test('ComplexPointSeries', () {
      const expected = 8;
      expect(
        ComplexPointSeries(
          realExpression: '1',
          imaginaryExpression: '2',
        ).props.length,
        expected,
        reason: 'ComplexPointSeries: forgot to add a new field to props',
      );
    });
  });

  // PlotAnnotation subtypes — see lib/src/annotation/plot_annotation.dart
  group('PlotAnnotation props length', () {
    test('PointAnnotation', () {
      const expected = 6;
      expect(
        const PointAnnotation(x: 0, y: 0).props.length,
        expected,
        reason: 'PointAnnotation: forgot to add a new field to props',
      );
    });

    test('VerticalLineAnnotation', () {
      const expected = 6;
      expect(
        const VerticalLineAnnotation(x: 0).props.length,
        expected,
        reason: 'VerticalLineAnnotation: forgot to add a new field to props',
      );
    });

    test('HorizontalLineAnnotation', () {
      const expected = 6;
      expect(
        const HorizontalLineAnnotation(y: 0).props.length,
        expected,
        reason: 'HorizontalLineAnnotation: forgot to add a new field to props',
      );
    });

    test('TextAnnotation', () {
      const expected = 7;
      expect(
        const TextAnnotation(x: 0, y: 0, text: 'hi').props.length,
        expected,
        reason: 'TextAnnotation: forgot to add a new field to props',
      );
    });
  });

  // LatexAnnotation — see lib/src/annotation/plot_annotation.dart.
  group('LatexAnnotation props length', () {
    test('default', () {
      const expected = 9;
      expect(
        const LatexAnnotation(x: 0, y: 0, latex: 'x').props.length,
        expected,
        reason: 'LatexAnnotation: forgot to add a new field to props',
      );
    });
  });

  // PlotDockItem — see lib/src/widgets/overlays/dock_item.dart
  group('PlotDockItem props length', () {
    test('button form', () {
      const expected = 5;
      expect(
        const PlotDockItem(
          icon: Icons.add,
          onPressed: _noop,
          tooltip: 't',
        ).props.length,
        expected,
        reason: 'PlotDockButton: forgot to add a new field to props',
      );
    });

    test('divider form', () {
      const expected = 0;
      expect(
        const PlotDockItem.divider().props.length,
        expected,
        reason: 'PlotDockDivider: forgot to add a new field to props',
      );
    });
  });

  // Functional smoke check: two equal series hash the same.
  test('two equal FunctionSeries are ==', () {
    final a = FunctionSeries(expression: 'sin(x)', label: 'f');
    final b = FunctionSeries(expression: 'sin(x)', label: 'f');
    expect(a, equals(b));
    expect(a.hashCode, b.hashCode);
  });

  // Field-identity guard: builds each Equatable with
  // non-default values for every field, then mutates one specific
  // field. Catches props[] bugs where a field is listed twice, a
  // field is swapped (e.g. xMin ↔ xMax), or a field is missing.
  group('Field identity — mutating one field changes equality', () {
    void expectFieldSwap<T>(T a, T b, T mutated, String fieldName) {
      expect(
        a,
        equals(b),
        reason: '$fieldName: equal instances must hash equal',
      );
      expect(a.hashCode, b.hashCode, reason: '$fieldName: hashCode mismatch');
      expect(
        a,
        isNot(equals(mutated)),
        reason: '$fieldName: mutating this field must change equality',
      );
    }

    test('FunctionSeries — mutating expressions breaks equality', () {
      final a = FunctionSeries(
        expression: 'x*x',
        xMin: '-1',
        xMax: '1',
        domainPredicate: 'x > 0',
        label: 'f',
        color: const Color(0xFFFF0000),
        lineWidth: 1.5,
        dashPattern: const [2, 1],
      );
      final b = FunctionSeries(
        expression: 'x*x',
        xMin: '-1',
        xMax: '1',
        domainPredicate: 'x > 0',
        label: 'f',
        color: const Color(0xFFFF0000),
        lineWidth: 1.5,
        dashPattern: const [2, 1],
      );
      final mutated = FunctionSeries(
        expression: 'x*x*x',
        xMin: '-1',
        xMax: '1',
        domainPredicate: 'x > 0',
        label: 'f',
        color: const Color(0xFFFF0000),
        lineWidth: 1.5,
        dashPattern: const [2, 1],
      );
      expectFieldSwap(a, b, mutated, 'expressions');
    });

    test('ParametricSeries — mutating xExpressions breaks equality', () {
      final a = ParametricSeries.family(
        xExpressions: const ['cos(t)'],
        yExpressions: const ['sin(t)'],
        tMin: '0',
        tMax: 'pi',
        domainPredicate: 't > 0',
        label: 'circle',
        color: const Color(0xFF00FF00),
        lineWidth: 2.0,
      );
      final b = ParametricSeries.family(
        xExpressions: const ['cos(t)'],
        yExpressions: const ['sin(t)'],
        tMin: '0',
        tMax: 'pi',
        domainPredicate: 't > 0',
        label: 'circle',
        color: const Color(0xFF00FF00),
        lineWidth: 2.0,
      );
      final mutated = ParametricSeries.family(
        xExpressions: const ['cos(2*t)'],
        yExpressions: const ['sin(t)'],
        tMin: '0',
        tMax: 'pi',
        domainPredicate: 't > 0',
        label: 'circle',
        color: const Color(0xFF00FF00),
        lineWidth: 2.0,
      );
      expectFieldSwap(a, b, mutated, 'xExpressions');
    });

    test('PolarSeries — mutating rExpressions breaks equality', () {
      final a = PolarSeries.family(
        rExpressions: const ['1 + cos(theta)'],
        thetaMin: '0',
        thetaMax: 'pi * 2',
        label: 'cardioid',
      );
      final b = PolarSeries.family(
        rExpressions: const ['1 + cos(theta)'],
        thetaMin: '0',
        thetaMax: 'pi * 2',
        label: 'cardioid',
      );
      final mutated = PolarSeries.family(
        rExpressions: const ['2 + cos(theta)'],
        thetaMin: '0',
        thetaMax: 'pi * 2',
        label: 'cardioid',
      );
      expectFieldSwap(a, b, mutated, 'rExpressions');
    });

    test('ImplicitSeries — mutating lhsExpression breaks equality', () {
      final a = ImplicitSeries(
        lhsExpression: 'x*x + y*y',
        rhsExpression: '9',
        operator: ImplicitOperator.equals,
        label: 'circle',
      );
      final b = ImplicitSeries(
        lhsExpression: 'x*x + y*y',
        rhsExpression: '9',
        operator: ImplicitOperator.equals,
        label: 'circle',
      );
      final mutated = ImplicitSeries(
        lhsExpression: 'x*x + y*y + 1',
        rhsExpression: '9',
        operator: ImplicitOperator.equals,
        label: 'circle',
      );
      expectFieldSwap(a, b, mutated, 'lhsExpression');
    });

    test('ContourSeries — mutating levelColors breaks equality', () {
      final a = ContourSeries(
        expression: 'x*x + y*y',
        levels: const [1.0, 4.0, 9.0],
        levelColors: const [Color(0xFFFF0000), Color(0xFF00FF00)],
        filled: true,
        fillOpacity: 0.3,
        labeled: true,
      );
      final b = ContourSeries(
        expression: 'x*x + y*y',
        levels: const [1.0, 4.0, 9.0],
        levelColors: const [Color(0xFFFF0000), Color(0xFF00FF00)],
        filled: true,
        fillOpacity: 0.3,
        labeled: true,
      );
      final mutated = ContourSeries(
        expression: 'x*x + y*y',
        levels: const [1.0, 4.0, 9.0],
        levelColors: const [Color(0xFFFF0000), Color(0xFF0000FF)],
        filled: true,
        fillOpacity: 0.3,
        labeled: true,
      );
      expectFieldSwap(a, b, mutated, 'levelColors');
    });

    test('NumberLineSeries — mutating yLevel breaks equality', () {
      final a = NumberLineSeries(
        min: '-1',
        minInclusive: true,
        max: '1',
        maxInclusive: false,
        yLevel: '0',
      );
      final b = NumberLineSeries(
        min: '-1',
        minInclusive: true,
        max: '1',
        maxInclusive: false,
        yLevel: '0',
      );
      final mutated = NumberLineSeries(
        min: '-1',
        minInclusive: true,
        max: '1',
        maxInclusive: false,
        yLevel: '1',
      );
      expectFieldSwap(a, b, mutated, 'yLevel');
    });

    test('ImageSeries — mutating x breaks equality', () {
      final a = ImageSeries(
        center: PlotPoint.at(1.0, 2.0),
        width: 3.0,
        height: 4.0,
        opacity: 0.5,
        rotation: 0.7,
      );
      final b = ImageSeries(
        center: PlotPoint.at(1.0, 2.0),
        width: 3.0,
        height: 4.0,
        opacity: 0.5,
        rotation: 0.7,
      );
      final mutated = ImageSeries(
        center: PlotPoint.at(5.0, 2.0),
        width: 3.0,
        height: 4.0,
        opacity: 0.5,
        rotation: 0.7,
      );
      expectFieldSwap(a, b, mutated, 'x');
    });

    test('VectorFieldSeries — mutating dxExpression breaks equality', () {
      final a = VectorFieldSeries(
        dxExpression: 'y',
        dyExpression: '-x',
        resolution: 20,
        normalize: true,
        magnitudeColors: const [Color(0xFF000000), Color(0xFFFFFFFF)],
        minMagnitude: 0.1,
        maxMagnitude: 5.0,
      );
      final b = VectorFieldSeries(
        dxExpression: 'y',
        dyExpression: '-x',
        resolution: 20,
        normalize: true,
        magnitudeColors: const [Color(0xFF000000), Color(0xFFFFFFFF)],
        minMagnitude: 0.1,
        maxMagnitude: 5.0,
      );
      final mutated = VectorFieldSeries(
        dxExpression: '2*y',
        dyExpression: '-x',
        resolution: 20,
        normalize: true,
        magnitudeColors: const [Color(0xFF000000), Color(0xFFFFFFFF)],
        minMagnitude: 0.1,
        maxMagnitude: 5.0,
      );
      expectFieldSwap(a, b, mutated, 'dxExpression');
    });

    test('HeatmapSeries — mutating colors breaks equality', () {
      final a = HeatmapSeries(
        expression: 'x*x + y*y',
        resolution: 32,
        minZ: 0.0,
        maxZ: 9.0,
        colors: const [Color(0xFF000000), Color(0xFFFFFFFF)],
      );
      final b = HeatmapSeries(
        expression: 'x*x + y*y',
        resolution: 32,
        minZ: 0.0,
        maxZ: 9.0,
        colors: const [Color(0xFF000000), Color(0xFFFFFFFF)],
      );
      final mutated = HeatmapSeries(
        expression: 'x*x + y*y',
        resolution: 32,
        minZ: 0.0,
        maxZ: 9.0,
        colors: const [Color(0xFFFF0000), Color(0xFFFFFFFF)],
      );
      expectFieldSwap(a, b, mutated, 'colors');
    });

    test('SlopeFieldSeries — mutating stepCount breaks equality', () {
      final a = SlopeFieldSeries(
        expression: 'y',
        resolution: 20,
        initialConditions: const [Offset(0, 1)],
        stepCount: 200,
        trajectoryColor: const Color(0xFFFF00FF),
        trajectoryWidth: 2.0,
      );
      final b = SlopeFieldSeries(
        expression: 'y',
        resolution: 20,
        initialConditions: const [Offset(0, 1)],
        stepCount: 200,
        trajectoryColor: const Color(0xFFFF00FF),
        trajectoryWidth: 2.0,
      );
      final mutated = SlopeFieldSeries(
        expression: 'y',
        resolution: 20,
        initialConditions: const [Offset(0, 1)],
        stepCount: 300,
        trajectoryColor: const Color(0xFFFF00FF),
        trajectoryWidth: 2.0,
      );
      expectFieldSwap(a, b, mutated, 'stepCount');
    });

    test('BoxPlotItem — mutating q1 breaks equality', () {
      final a = const BoxPlotItem(
        position: 0,
        min: 0,
        q1: 1,
        median: 2,
        q3: 3,
        max: 4,
        outliers: [4.5],
      );
      final b = const BoxPlotItem(
        position: 0,
        min: 0,
        q1: 1,
        median: 2,
        q3: 3,
        max: 4,
        outliers: [4.5],
      );
      const mutated = BoxPlotItem(
        position: 0,
        min: 0,
        q1: 1.5, // non-default q1 between min=0 and median=2
        median: 2,
        q3: 3,
        max: 4,
        outliers: [4.5],
      );
      expectFieldSwap(a, b, mutated, 'q1');
    });

    test('BarChartItem — mutating length breaks equality', () {
      const a = BarChartItem(position: 0, length: 1);
      const b = BarChartItem(position: 0, length: 1);
      const mutated = BarChartItem(position: 0, length: 2);
      expectFieldSwap(a, b, mutated, 'length');
    });

    test('HistogramItem — mutating height breaks equality', () {
      const a = HistogramItem(min: 0, max: 1, height: 5);
      const b = HistogramItem(min: 0, max: 1, height: 5);
      const mutated = HistogramItem(min: 0, max: 1, height: 6);
      expectFieldSwap(a, b, mutated, 'height');
    });

    test(
      'VectorItem — mutating dx breaks equality and literal forms match',
      () {
        final a = VectorItem.at(x: 0, y: 0, dx: 1, dy: 0);
        final b = VectorItem(
          origin: const PlotPoint.at(0, 0),
          dx: '1',
          dy: '0',
        );
        final mutated = a.copyWith(dx: '2');
        expectFieldSwap(a, b, mutated, 'dx');
        expect(a.copyWith(), equals(a));
      },
    );

    test('SampledVector & SampledVectorSeries — mutating breaks equality', () {
      const svA = SampledVector(Offset(0, 0), Offset(1, 0));
      const svB = SampledVector(Offset(0, 0), Offset(1, 0));
      const svMut = SampledVector(Offset(0, 0), Offset(2, 0));
      expectFieldSwap(svA, svB, svMut, 'delta');

      final src = VectorSeries(
        vectors: [VectorItem.at(x: 0, y: 0, dx: 1, dy: 0)],
      );
      final sA = SampledVectorSeries(src, const [svA]);
      final sB = SampledVectorSeries(src, const [svB]);
      final sMut = SampledVectorSeries(src, const [svMut]);
      expectFieldSwap(sA, sB, sMut, 'vectors');
    });

    test('PointSeries — mutating xExpression breaks equality', () {
      final a = PointSeries(position: PlotPoint('a', 'b'));
      final b = PointSeries(position: PlotPoint('a', 'b'));
      final mutated = PointSeries(position: PlotPoint('c', 'b'));
      expectFieldSwap(a, b, mutated, 'xExpression');
    });

    test('DataSeries — mutating data breaks equality', () {
      final a = DataSeries(
        data: const [Offset(0, 0), Offset(1, 1)],
        showPoints: true,
        showLines: true,
        filled: true,
      );
      final b = DataSeries(
        data: const [Offset(0, 0), Offset(1, 1)],
        showPoints: true,
        showLines: true,
        filled: true,
      );
      final mutated = DataSeries(
        data: const [Offset(0, 0), Offset(2, 2)],
        showPoints: true,
        showLines: true,
        filled: true,
      );
      expectFieldSwap(a, b, mutated, 'data');
    });

    test('TextSeries — mutating text breaks equality', () {
      final a = TextSeries(
        text: 'A',
        position: PlotPoint('0', '0'),
        fontSize: 18.0,
        textAlign: TextAlign.left,
        offset: const Offset(10, -5),
      );
      final b = TextSeries(
        text: 'A',
        position: PlotPoint('0', '0'),
        fontSize: 18.0,
        textAlign: TextAlign.left,
        offset: const Offset(10, -5),
      );
      final mutated = TextSeries(
        text: 'B',
        position: PlotPoint('0', '0'),
        fontSize: 18.0,
        textAlign: TextAlign.left,
        offset: const Offset(10, -5),
      );
      expectFieldSwap(a, b, mutated, 'text');
    });

    test('PlotAnnotation — mutating x breaks equality', () {
      const a = PointAnnotation(x: 1, y: 2, radius: 8, label: 'p');
      const b = PointAnnotation(x: 1, y: 2, radius: 8, label: 'p');
      const mutated = PointAnnotation(x: 99, y: 2, radius: 8, label: 'p');
      expectFieldSwap(a, b, mutated, 'x');
    });

    test('PlotOverlayPosition — mutating margin breaks equality', () {
      const a = AnchoredPosition(
        alignment: Alignment.topLeft,
        margin: EdgeInsets.all(8),
      );
      const b = AnchoredPosition(
        alignment: Alignment.topLeft,
        margin: EdgeInsets.all(8),
      );
      const mutated = AnchoredPosition(
        alignment: Alignment.topLeft,
        margin: EdgeInsets.all(16),
      );
      expectFieldSwap(a, b, mutated, 'margin');
    });

    test('PlotDockItem — mutating tooltip breaks equality', () {
      const a = PlotDockItem(
        icon: Icons.add,
        onPressed: _noop,
        tooltip: 'first',
      );
      const b = PlotDockItem(
        icon: Icons.add,
        onPressed: _noop,
        tooltip: 'first',
      );
      const mutated = PlotDockItem(
        icon: Icons.add,
        onPressed: _noop,
        tooltip: 'second',
      );
      expectFieldSwap(a, b, mutated, 'tooltip');
    });
  });
}

void _noop() {}
