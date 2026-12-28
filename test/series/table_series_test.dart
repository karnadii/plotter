// TableSeries with computed columns.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/series_renderers/table_series_renderer.dart';

/// Counts painted pixels for one rendered table column, so per-column
/// presentation overrides can be asserted behaviorally rather than by type.
Future<int> _paintedPixels(
  TableSeries series,
  SampledTableColumn column,
) async {
  const size = Size(300, 200);
  final config = ResolvedConfig(
    viewport: const vp.ViewportSpec(xMin: -1, xMax: 4, yMin: -1, yMax: 5),
  );
  final ctx = PlotRenderContext(config, const PanZoom(), size);
  final recorder = PictureRecorder();
  TableSeriesRenderer().render(
    Canvas(recorder),
    ctx,
    SampledTableSeries(series, [column]),
    const Color(0xFF00FF00),
  );
  final image = await recorder.endRecording().toImage(300, 200);
  final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
  var painted = 0;
  for (var i = 3; i < bytes!.lengthInBytes; i += 4) {
    if (bytes.getUint8(i) > 0) painted++;
  }
  return painted;
}

void main() {
  group('TableSeries', () {
    test('literal and computed columns resolve against row index', () async {
      final series = TableSeries(
        columns: [
          const TableColumn.values('literal', [1, 2, 3]),
          const TableColumn.expression('doubled', '2*x'),
        ],
      );
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: -1, xMax: 4, yMin: -1, yMax: 8),
      );
      final sampler = SyncExpressionSampler(parser: MathParser());
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: config,
          panZoom: const PanZoom(),
          size: const Size(300, 200),
          revision: 1,
        ),
      );
      final sampled = frame.series.single as SampledTableSeries;
      expect(sampled.columns, hasLength(2));
      expect(sampled.columns[0].values, orderedEquals([1.0, 2.0, 3.0]));
      expect(sampled.columns[1].values, orderedEquals([0.0, 2.0, 4.0]));
    });

    test('computed columns see plot parameters', () async {
      final series = TableSeries(
        columns: const [TableColumn.expression('scaled', 'a*x')],
      );
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: -1, xMax: 4, yMin: -1, yMax: 10),
      );
      final sampler = SyncExpressionSampler(parser: MathParser());
      // With no literal column the row count is zero; add a literal driver.
      final withDriver = TableSeries(
        columns: [
          const TableColumn.values('x', [0, 1, 2]),
          const TableColumn.expression('scaled', 'a*x'),
        ],
      );
      final frame = await sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [withDriver]),
          config: config,
          panZoom: const PanZoom(),
          size: const Size(300, 200),
          revision: 1,
          parameters: const PlotParameters({'a': 3.0}),
        ),
      );
      final sampled = frame.series.single as SampledTableSeries;
      expect(sampled.columns[1].values, orderedEquals([0.0, 3.0, 6.0]));
      expect(series.columns, hasLength(1));
    });

    test('validation rejects ambiguous and empty columns', () {
      expect(() => const TableColumn.values('a', [1]), returnsNormally);
      expect(() => TableSeries(columns: const []), throwsArgumentError);
      final computedOnly = TableSeries(
        columns: const [TableColumn.expression('computed', 'x')],
      );
      expect(computedOnly.columns.single.isComputed, isTrue);
    });

    test('per-column metadata participates in equality and copyWith', () {
      const base = TableColumn.values('a', [1, 2]);
      const styled = TableColumn.values(
        'a',
        [1, 2],
        showPoints: false,
        showLines: true,
        color: Color(0xFFAABBCC),
      );
      expect(base, isNot(styled));
      expect(base.hashCode, isNot(styled.hashCode));

      final copy = styled.copyWith();
      expect(copy, styled);

      final cleared = styled.copyWith(
        clearShowPoints: true,
        clearShowLines: true,
        clearColor: true,
      );
      expect(cleared, base);
      expect(cleared.showPoints, isNull);
      expect(cleared.showLines, isNull);
      expect(cleared.color, isNull);

      final renamed = base.copyWith(name: 'b');
      expect(renamed.name, 'b');
      expect(renamed.values, orderedEquals([1.0, 2.0]));
      expect(renamed.isComputed, isFalse);
    });

    test('per-column metadata survives sampling', () async {
      const color = Color(0xFF123456);
      final series = TableSeries(
        columns: [
          const TableColumn.values(
            'literal',
            [1, 2, 3],
            showPoints: false,
            showLines: true,
            color: color,
          ),
          const TableColumn.expression('computed', '2*x', showPoints: true),
        ],
        showPoints: false,
        showLines: false,
      );
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: ResolvedConfig(),
          panZoom: const PanZoom(),
          size: const Size(300, 200),
          revision: 1,
        ),
      );
      final columns = (frame.series.single as SampledTableSeries).columns;
      expect(columns[0].showPoints, isFalse);
      expect(columns[0].showLines, isTrue);
      expect(columns[0].color, color);
      // A null override stays null so the renderer inherits series flags.
      expect(columns[1].showPoints, isTrue);
      expect(columns[1].showLines, isNull);
      expect(columns[1].color, isNull);
    });

    test('per-column overrides change what the renderer paints', () async {
      final values = [1.0, 2.0, 3.0];
      final pointsByDefault = TableSeries(
        columns: const [
          TableColumn.values('a', [1, 2, 3]),
        ],
      );
      final pointsDisabled = TableSeries(
        columns: const [
          TableColumn.values('a', [1, 2, 3], showPoints: false),
        ],
      );
      final defaultPixels = await _paintedPixels(
        pointsByDefault,
        SampledTableColumn('a', values),
      );
      final disabledPixels = await _paintedPixels(
        pointsDisabled,
        SampledTableColumn('a', values, showPoints: false),
      );
      expect(defaultPixels, greaterThan(0));
      expect(disabledPixels, lessThan(defaultPixels));

      final linesEnabled = TableSeries(
        columns: const [
          TableColumn.values('a', [1, 2, 3], showLines: true),
        ],
      );
      final linePixels = await _paintedPixels(
        linesEnabled,
        SampledTableColumn('a', values, showLines: true),
      );
      expect(linePixels, greaterThan(disabledPixels));
    });

    test('columns carry drag descriptors and regression attachment', () {
      const plain = TableColumn.values('a', [1, 2, 3]);
      expect(plain.toRegressionSeries([1, 2, 3]), isNull);
      expect(plain.toDraggablePoint(), isNull);

      const configured = TableColumn.values(
        'a',
        [1, 2, 3],
        regressionModel: RegressionModel.linear,
        regressionDegree: 3,
        regressionShowResiduals: true,
        dragMode: DragMode.vertical,
        xParam: 'row',
        yParam: 'value',
      );
      expect(plain, isNot(configured));

      final fit = configured.toRegressionSeries([1, 2, 3])!;
      expect(fit.model, RegressionModel.linear);
      expect(fit.degree, 3);
      expect(fit.showResiduals, isTrue);
      expect(fit.data, hasLength(3));
      expect(fit.data.first.dx, 0.0);
      expect(fit.data.first.dy, 1.0);
      expect(fit.label, 'a fit');
      expect(configured.toRegressionSeries([1, double.nan]), isNull);

      final draggable = configured.toDraggablePoint()!;
      expect(draggable.xParam, 'row');
      expect(draggable.yParam, 'value');
      expect(draggable.dragMode, DragMode.vertical);

      final incomplete = TableColumn.values('a', [
        1,
        2,
      ], dragMode: DragMode.free);
      expect(incomplete.toDraggablePoint, throwsArgumentError);

      final copy = configured.copyWith();
      expect(copy, configured);
      final cleared = configured.copyWith(
        clearRegressionModel: true,
        clearDragMode: true,
        clearXParam: true,
        clearYParam: true,
      );
      expect(cleared.regressionModel, isNull);
      expect(cleared.dragMode, isNull);
      expect(cleared.toRegressionSeries([1, 2, 3]), isNull);
    });

    test('sampler emits a regression fit for attached columns', () async {
      final series = TableSeries(
        columns: [
          const TableColumn.values('observed', [
            1,
            2,
            3,
            4,
          ], regressionModel: RegressionModel.linear),
          const TableColumn.values('plain', [2, 1, 4, 3]),
        ],
        showLines: true,
      );
      final frame = await SyncExpressionSampler().sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: ResolvedConfig(),
          panZoom: const PanZoom(),
          size: const Size(300, 200),
          revision: 1,
        ),
      );
      expect(frame.series, hasLength(2));
      expect(frame.series.first, isA<SampledTableSeries>());
      final fit = frame.series.last as SampledRegressionSeries;
      expect((fit.source as RegressionSeries).label, 'observed fit');
      expect(fit.fitted.length, greaterThan(2));
      expect(fit.samples, hasLength(4));
      // A perfect linear fit has zero residuals.
      for (final s in fit.samples) {
        expect(s.predicted, closeTo(s.observed, 1e-9));
      }
    });

    test('renderer is registered and a table renders', () {
      final series = TableSeries(
        columns: const [
          TableColumn.values('a', [1, 2, 3]),
        ],
        showLines: true,
      );
      expect(PlotPainterUtils.rendererFor(series), isA<TableSeriesRenderer>());
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(xMin: -1, xMax: 4, yMin: -1, yMax: 4),
      );
      const size = Size(300, 200);
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final recorder = PictureRecorder();
      PlotPainterUtils.rendererFor(series)!.render(
        Canvas(recorder),
        ctx,
        SampledTableSeries(series, const [
          SampledTableColumn('a', [1.0, 2.0, 3.0]),
        ]),
        const Color(0xFF00FF00),
      );
      expect(recorder.endRecording(), isNotNull);
    });
  });
}
