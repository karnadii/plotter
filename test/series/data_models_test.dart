// Coverage-focused contracts for the table and regression series models.
//
// Exercises both constructors of TableColumn, TableSeries / RegressionSeries
// validation paths that are reachable through the public API, copyWith
// (including explicit-null sentinel clearing), Equatable props, and
// defaultLabel.

import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

void main() {
  group('TableColumn model', () {
    test('values constructor stores literals and isComputed is false', () {
      const column = TableColumn.values('a', [1.0, 2.0]);
      expect(column.name, 'a');
      expect(column.values, [1.0, 2.0]);
      expect(column.expression, isNull);
      expect(column.isComputed, isFalse);
    });

    test(
      'expression constructor stores an expression and isComputed is true',
      () {
        const column = TableColumn.expression('b', 'x*x');
        expect(column.name, 'b');
        expect(column.values, isNull);
        expect(column.expression, 'x*x');
        expect(column.isComputed, isTrue);
      },
    );

    test('props compare name, values and expression', () {
      expect(
        const TableColumn.values('a', [1.0]),
        const TableColumn.values('a', [1.0]),
      );
      expect(
        const TableColumn.values('a', [1.0]),
        isNot(const TableColumn.values('b', [1.0])),
      );
      expect(
        const TableColumn.values('a', [1.0]),
        isNot(const TableColumn.values('a', [2.0])),
      );
      expect(
        const TableColumn.expression('a', 'x'),
        isNot(const TableColumn.expression('a', 'x+1')),
      );
      expect(
        const TableColumn.values('a', [1.0]),
        isNot(const TableColumn.expression('a', '1')),
      );
      expect(
        const TableColumn.values('a', [1.0]).hashCode,
        const TableColumn.values('a', [1.0]).hashCode,
      );
    });
  });

  group('TableSeries model', () {
    TableSeries makeSeries() => TableSeries(
      columns: const [
        TableColumn.values('a', [1.0, 2.0]),
        TableColumn.expression('b', 'x*x'),
      ],
      showPoints: true,
      showLines: false,
      label: 'tbl',
      style: const SeriesStyle(lineWidth: 2),
      color: const Color(0xFF123456),
      lineWidth: 3,
      dashPattern: const [4, 2],
      yAxis: YAxisSide.right,
      showInLegend: false,
    );

    test('rejects an empty column list', () {
      expect(() => TableSeries(columns: const []), throwsArgumentError);
    });

    test('non-const column construction resolves both constructors', () {
      final literal = TableColumn.values('a', [1.0, 2.0]);
      final computed = TableColumn.expression('b', 'x*x');
      expect(literal.isComputed, isFalse);
      expect(computed.isComputed, isTrue);
      final series = TableSeries(columns: [literal, computed]);
      expect(series.columns, [literal, computed]);
    });

    test('accepts literal-only and computed-only tables', () {
      expect(
        () => TableSeries(
          columns: const [
            TableColumn.values('a', [1.0]),
          ],
        ),
        returnsNormally,
      );
      expect(
        () => TableSeries(columns: const [TableColumn.expression('b', 'x')]),
        returnsNormally,
      );
    });

    test('copyWith replaces every field and round-trips', () {
      final base = makeSeries();
      final changed = base.copyWith(
        columns: const [
          TableColumn.values('z', [3.0]),
        ],
        showPoints: false,
        showLines: true,
        label: 'changed',
        style: const SeriesStyle(lineWidth: 7),
        color: const Color(0xFFFF0000),
        lineWidth: 9,
        dashPattern: const [1, 2, 3],
        yAxis: YAxisSide.left,
        showInLegend: true,
      );
      expect(changed.columns, [
        const TableColumn.values('z', [3.0]),
      ]);
      expect(changed.showPoints, isFalse);
      expect(changed.showLines, isTrue);
      expect(changed.label, 'changed');
      expect(changed.style!.lineWidth, 9);
      expect(changed.style!.color, const Color(0xFFFF0000));
      expect(changed.style!.lineWidth, 9);
      expect(changed.style!.dashPattern, [1, 2, 3]);
      expect(changed.yAxis, YAxisSide.left);
      expect(changed.showInLegend, isTrue);

      final restored = changed.copyWith(
        columns: base.columns,
        showPoints: base.showPoints,
        showLines: base.showLines,
        label: base.label,
        style: base.style,
        color: base.style?.color,
        lineWidth: base.style?.lineWidth,
        dashPattern: base.style?.dashPattern,
        yAxis: base.yAxis,
        showInLegend: base.showInLegend,
      );
      expect(restored, base);
    });

    test('copyWith with no arguments preserves all fields', () {
      final base = makeSeries();
      expect(base.copyWith(), base);
    });

    test('copyWith can explicitly clear nullable fields', () {
      final cleared = makeSeries().copyWith(clearLabel: true, clearStyle: true);
      expect(cleared.label, isNull);
      expect(cleared.style, isNull);
    });

    test('props include columns and render flags', () {
      final base = makeSeries();
      expect(base, makeSeries());
      expect(base.hashCode, makeSeries().hashCode);
      expect(base, isNot(base.copyWith(showPoints: false)));
      expect(base, isNot(base.copyWith(showLines: true)));
      expect(
        base,
        isNot(
          base.copyWith(
            columns: const [
              TableColumn.values('x', [1]),
            ],
          ),
        ),
      );
      expect(base, isNot(base.copyWith(label: 'other')));
      expect(base, isNot(base.copyWith(yAxis: YAxisSide.left)));
      expect(base, isNot(base.copyWith(showInLegend: true)));
    });
  });

  group('RegressionSeries model', () {
    List<Offset> makeData() => const [Offset(0, 1), Offset(1, 3), Offset(2, 5)];

    RegressionSeries makeSeries() => RegressionSeries(
      data: makeData(),
      model: RegressionModel.polynomial,
      degree: 3,
      showResiduals: true,
      sampleCount: 200,
      label: 'fit',
      style: const SeriesStyle(lineWidth: 2),
      color: const Color(0xFF00FF00),
      lineWidth: 4,
      dashPattern: const [5, 3],
      yAxis: YAxisSide.right,
      showInLegend: false,
    );

    test('defaults are linear / degree 2 / no residuals / 120 samples', () {
      final series = RegressionSeries(data: makeData());
      expect(series.model, RegressionModel.linear);
      expect(series.degree, 2);
      expect(series.showResiduals, isFalse);
      expect(series.sampleCount, 120);
    });

    test('rejects fewer than two data points', () {
      expect(
        () => RegressionSeries(data: const [Offset(0, 0)]),
        throwsArgumentError,
      );
      expect(() => RegressionSeries(data: const []), throwsArgumentError);
    });

    test('rejects degree outside [1, 12]', () {
      expect(
        () => RegressionSeries(data: makeData(), degree: 0),
        throwsArgumentError,
      );
      expect(
        () => RegressionSeries(data: makeData(), degree: 13),
        throwsArgumentError,
      );
      expect(
        () => RegressionSeries(data: makeData(), degree: 1),
        returnsNormally,
      );
      expect(
        () => RegressionSeries(data: makeData(), degree: 12),
        returnsNormally,
      );
    });

    test('rejects sampleCount outside [2, 4000]', () {
      expect(
        () => RegressionSeries(data: makeData(), sampleCount: 1),
        throwsArgumentError,
      );
      expect(
        () => RegressionSeries(data: makeData(), sampleCount: 4001),
        throwsArgumentError,
      );
      expect(
        () => RegressionSeries(data: makeData(), sampleCount: 2),
        returnsNormally,
      );
      expect(
        () => RegressionSeries(data: makeData(), sampleCount: 4000),
        returnsNormally,
      );
    });

    test('rejects non-finite data values', () {
      for (final bad in <Offset>[
        const Offset(double.nan, 1),
        const Offset(0, double.infinity),
        const Offset(double.negativeInfinity, 2),
        const Offset(1, double.nan),
      ]) {
        expect(
          () => RegressionSeries(data: [const Offset(0, 0), bad]),
          throwsArgumentError,
        );
      }
    });

    test('every RegressionModel variant is accepted', () {
      for (final model in RegressionModel.values) {
        expect(RegressionSeries(data: makeData(), model: model).model, model);
      }
    });

    test('copyWith replaces every field and round-trips', () {
      final base = makeSeries();
      final changed = base.copyWith(
        data: const [Offset(0, 2), Offset(1, 4)],
        model: RegressionModel.exponential,
        degree: 5,
        showResiduals: false,
        sampleCount: 50,
        label: 'other',
        style: const SeriesStyle(lineWidth: 9),
        color: const Color(0xFF0000FF),
        lineWidth: 6,
        dashPattern: const [2, 2],
        yAxis: YAxisSide.left,
        showInLegend: true,
      );
      expect(changed.data, [const Offset(0, 2), const Offset(1, 4)]);
      expect(changed.model, RegressionModel.exponential);
      expect(changed.degree, 5);
      expect(changed.showResiduals, isFalse);
      expect(changed.sampleCount, 50);
      expect(changed.label, 'other');
      expect(changed.style!.lineWidth, 6);
      expect(changed.style!.color, const Color(0xFF0000FF));
      expect(changed.style!.lineWidth, 6);
      expect(changed.style!.dashPattern, [2, 2]);
      expect(changed.yAxis, YAxisSide.left);
      expect(changed.showInLegend, isTrue);

      final restored = changed.copyWith(
        data: base.data,
        model: base.model,
        degree: base.degree,
        showResiduals: base.showResiduals,
        sampleCount: base.sampleCount,
        label: base.label,
        style: base.style,
        color: base.style?.color,
        lineWidth: base.style?.lineWidth,
        dashPattern: base.style?.dashPattern,
        yAxis: base.yAxis,
        showInLegend: base.showInLegend,
      );
      expect(restored, base);
    });

    test('copyWith with no arguments preserves all fields', () {
      final base = makeSeries();
      expect(base.copyWith(), base);
    });

    test('copyWith can explicitly clear nullable fields', () {
      final cleared = makeSeries().copyWith(clearLabel: true, clearStyle: true);
      expect(cleared.label, isNull);
      expect(cleared.style, isNull);
    });

    test('props include fit inputs and render flags', () {
      final base = makeSeries();
      expect(base, makeSeries());
      expect(base.hashCode, makeSeries().hashCode);
      expect(base, isNot(base.copyWith(model: RegressionModel.linear)));
      expect(base, isNot(base.copyWith(degree: 4)));
      expect(base, isNot(base.copyWith(showResiduals: false)));
      expect(base, isNot(base.copyWith(sampleCount: 80)));
      expect(
        base,
        isNot(base.copyWith(data: const [Offset(0, 9), Offset(1, 9)])),
      );
      expect(base, isNot(base.copyWith(label: 'other')));
      expect(base, isNot(base.copyWith(yAxis: YAxisSide.left)));
      expect(base, isNot(base.copyWith(showInLegend: true)));
    });
  });
}
