import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/rendering/drawing/path_utils.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/sampling/regression_fit.dart';

class _Host extends PlotSeries {
  _Host({super.visible});
  @override
  String defaultLabel(int index) => "host";
  @override
  List<Object?> get props => baseProps;
}

class _DynamicSample extends SampledSeries {
  const _DynamicSample(super.source, this.value);
  final double value;
  @override
  ViewportRange get xExtent => ViewportRange(value, value + 1);
  @override
  ViewportRange get yExtent => ViewportRange(value, value + 1);
}

class _Renderer extends SeriesRenderer {
  int calls = 0;
  bool returnSample = true;
  @override
  SampledSeries? sample(PlotSeries series, SeriesSampleContext context) {
    calls++;
    if (!returnSample) return null;
    return _DynamicSample(series, context.evaluate('a', 0));
  }

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {}
}

void main() {
  test('regression rank is independent of response scale', () {
    final fit = fitRegression(
      RegressionSeries(data: const [Offset(0, 1e13), Offset(1, 2e13)]),
    );
    expect(fit.fitted.first.dy / 1e13, closeTo(1, 1e-10));
    expect(fit.fitted.last.dy / 1e13, closeTo(2, 1e-10));
  });

  test('dash budget preserves visible geometry for unresolvable pattern', () {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(100, 0);
    // Bounded (~10k segments) on old code; not a hanging baseline.
    final result = dashPath(path, const [0.005, 0.005]);
    expect(result.computeMetrics().length, 1);
  });

  test('the sample hook of a host is used for fit and final sample; current sample wins', () async {
    final source = _Host();
    final renderer = _Renderer();
    final sampler = SyncExpressionSampler();
    Future<PlotFrame> sample(double a, int revision) => sampler.sample(
      PlotSampleRequest(
        spec: PlotSpec(series: [source]),
        config: ResolvedConfig(
          renderers: PlotRenderers(series: {_Host: renderer}),
        ),
        panZoom: const PanZoom(),
        size: const Size(400, 300),
        parameters: PlotParameters({'a': a}),
        revision: revision,
      ),
    );
    final first = await sample(50, 1);
    expect(first.fittedViewport!.xMin, greaterThan(40));
    expect(first.series.single, isA<_DynamicSample>());
    final second = await sample(80, 2);
    expect((second.series.single as _DynamicSample).value, 80);
    renderer.returnSample = false;
    final fallback = await sample(80, 3);
    expect(fallback.series.single, isA<SampledRawSeries>());
  });

  test(
    'fresh host samples are published and repaint despite source-only equality',
    () async {
      final source = _Host();
      final renderer = _Renderer();
      final sampler = SyncExpressionSampler();
      final config = ResolvedConfig(
        viewport: const ViewportSpec.square(10),
        renderers: PlotRenderers(series: {_Host: renderer}),
      );
      Future<PlotFrame> sample(double a) => sampler.sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [source]),
          config: config,
          panZoom: const PanZoom(),
          size: const Size(400, 300),
          parameters: PlotParameters({'a': a}),
          revision: a.toInt(),
        ),
      );
      final first = await sample(1);
      final second = await sample(2);
      expect((second.series.single as _DynamicSample).value, 2);
      final oldPainter = StaticPlotPainter(
        frame: first,
        config: config,
        seriesIndex: 0,
      );
      final newPainter = StaticPlotPainter(
        frame: second,
        config: config,
        seriesIndex: 0,
      );
      expect(newPainter.shouldRepaint(oldPainter), isTrue);
    },
  );

  test('hidden host not sampled and its slot is preserved', () async {
    final renderer = _Renderer();
    final frame = await SyncExpressionSampler().sample(
      PlotSampleRequest(
        spec: PlotSpec(
          series: [
            _Host(visible: false),
            PointSeries(position: const PlotPoint.at(1, 1)),
          ],
        ),
        config: ResolvedConfig(
          renderers: PlotRenderers(series: {_Host: renderer}),
        ),
        panZoom: const PanZoom(),
        size: const Size(400, 300),
        revision: 1,
      ),
    );
    expect(renderer.calls, 0);
    expect(frame.series, hasLength(2));
    expect(frame.series.first.source.visible, isFalse);
    expect(frame.series.first, isA<SampledHiddenSeries>());
  });
  test('subpixel dash fallback covers line segments and rings', () {
    final segments = [(start: const Offset(0, 0), end: const Offset(100, 0))];
    final dashed = dashedLineSegmentsPath(segments, const [0.005, 0.005]);
    expect(dashed.computeMetrics().length, 1);
    final ring = circularRingPath(
      Offset.zero,
      30,
      dashPattern: const [0.005, 0.005],
    );
    expect(ring.computeMetrics().length, 1);
  });

  test(
    'hidden curves leave visible interactive density and palette slots intact',
    () async {
      final visible = FunctionSeries(expression: 'sin(5*x)');
      final hidden = FunctionSeries.family(
        expressions: ['x', '2*x'],
        visible: false,
      );
      Future<PlotFrame> sample(List<PlotSeries> series) =>
          SyncExpressionSampler().sample(
            PlotSampleRequest(
              spec: PlotSpec(series: series),
              config: ResolvedConfig(viewport: const ViewportSpec.square(10)),
              panZoom: const PanZoom(),
              size: const Size(400, 300),
              phase: PlotSamplingPhase.interactive,
              revision: 1,
            ),
          );
      final alone = await sample([visible]);
      final many = await sample([for (var i = 0; i < 24; i++) hidden, visible]);
      expect(many.series.length, 49);
      expect(
        many.series
            .take(48)
            .every((s) => s is SampledHiddenSeries && !s.source.visible),
        isTrue,
      );
      expect(
        (many.series.last as SampledCurveSeries).curve.points,
        (alone.series.single as SampledCurveSeries).curve.points,
      );
    },
  );

  test(
    'table reserves regression slot even when input cannot fit or when hidden',
    () async {
      final table = TableSeries(
        columns: [
          const TableColumn.values('one', [
            1,
          ], regressionModel: RegressionModel.linear),
        ],
      );
      Future<PlotFrame> sample(TableSeries series) =>
          SyncExpressionSampler().sample(
            PlotSampleRequest(
              spec: PlotSpec(
                series: [
                  series,
                  PointSeries(position: const PlotPoint.at(1, 1)),
                ],
              ),
              config: ResolvedConfig(viewport: const ViewportSpec.square(10)),
              panZoom: const PanZoom(),
              size: const Size(400, 300),
              revision: 1,
            ),
          );
      final visible = await sample(table);
      final hidden = await sample(table.copyWith(visible: false));
      expect(visible.series, hasLength(3));
      expect(hidden.series, hasLength(3));
      expect(visible.series[1].source.visible, isFalse);
      expect(hidden.series[1].source.visible, isFalse);
      expect(hidden.series.take(2), everyElement(isA<SampledHiddenSeries>()));
      expect(visible.series[1], isA<SampledRawSeries>());
    },
  );

  test('hidden marker is geometry-free and rejects a visible source', () {
    final series = PointSeries(position: const PlotPoint.at(1, 1));
    expect(() => SampledHiddenSeries(series), throwsArgumentError);
    final hidden = SampledHiddenSeries(series.copyWith(visible: false));
    expect(hidden.isDefined, isFalse);
    expect(hidden.pointsOfInterest, isEmpty);
    expect(hidden.xExtent, isNull);
    expect(hidden.yExtent, isNull);
  });

  test(
    'visible, hidden and visible again retain palette slots and sample types',
    () async {
      final source = FunctionSeries(expression: 'sin(x)');
      final hidden = source.copyWith(visible: false);
      final other = PointSeries(position: const PlotPoint.at(1, 1));
      final sampler = SyncExpressionSampler();
      Future<PlotFrame> sample(PlotSeries first, int revision) =>
          sampler.sample(
            PlotSampleRequest(
              spec: PlotSpec(series: [first, other]),
              config: ResolvedConfig(viewport: const ViewportSpec.square(10)),
              panZoom: const PanZoom(),
              size: const Size(400, 300),
              revision: revision,
            ),
          );
      final before = await sample(source, 1);
      final off = await sample(hidden, 2);
      final stillOff = await sample(hidden, 3);
      final after = await sample(source, 4);
      expect(before.series.first, isA<SampledCurveSeries>());
      expect(off.series.first, isA<SampledHiddenSeries>());
      expect(stillOff.series.first, same(off.series.first));
      expect(after.series.first, isA<SampledCurveSeries>());
      final originalPoints =
          (before.series.first as SampledCurveSeries).curve.points;
      expect(originalPoints, isNotEmpty);
      expect(
        (after.series.first as SampledCurveSeries).curve.points,
        originalPoints,
      );
      expect(after.series.last, same(before.series.last));
    },
  );
}
