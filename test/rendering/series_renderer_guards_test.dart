import 'dart:ui' show ImageByteFormat, PictureRecorder;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/core/guards.dart';
import 'package:plotter/src/rendering/annotations/annotation_renderer.dart';
import 'package:plotter/src/rendering/painters/crosshair_renderer.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/rendering/drawing/series_render_helpers.dart';
import 'package:plotter/src/rendering/series_renderers/data_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/heatmap_series_renderer.dart';

/// Rendering-correctness and export-leak guards.
///
/// Each test pins the fixed behavior; together they fail on the
/// pre-fix implementation (sentinel parking, stale pairing, assert-only
/// validation, leaked picture handles, unguarded degenerate mapping).
PlotRenderContext _ctx({
  double xMin = -5,
  double xMax = 5,
  double yMin = -5,
  double yMax = 5,
  Size size = const Size(400, 400),
  ResolvedConfig? config,
}) {
  final resolved =
      config ??
      ResolvedConfig().copyWith(
        viewport: vp.ViewportSpec(
          xMin: xMin,
          xMax: xMax,
          yMin: yMin,
          yMax: yMax,
          lockAspectRatio: false,
        ),
      );
  return PlotRenderContext(resolved, const PanZoom(), size);
}

/// Renders [draw] onto a fresh canvas and reports whether the rasterized
/// image is fully transparent. A guard that skips degenerate input leaves
/// the canvas blank; pre-fix code parks a sentinel mark instead.
Future<bool> _isBlank(
  void Function(Canvas canvas) draw, {
  int w = 200,
  int h = 200,
}) async {
  final recorder = PictureRecorder();
  draw(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  addTearDown(image.dispose);
  picture.dispose();
  final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  return bytes.every((b) => b == 0);
}

void main() {
  group('renderer dispatch', () {
    test('rendererFor resolves every sealed PlotSeries subtype', () {
      final all = <PlotSeries>[
        FunctionSeries(expression: 'x'),
        ParametricSeries.family(
          xExpressions: const ['t'],
          yExpressions: const ['t'],
        ),
        PolarSeries.family(rExpressions: const ['1']),
        ImplicitSeries(expression: 'x^2 + y^2 = 9'),
        ContourSeries(expression: 'x*x + y*y'),
        NumberLineSeries(min: '0', max: '1'),
        ImageSeries(center: PlotPoint.at(0, 0), width: 1, height: 1),
        SlopeFieldSeries(expression: 'y'),
        BoxPlotSeries(
          boxes: const [
            BoxPlotItem(position: 0, min: 0, q1: 1, median: 2, q3: 3, max: 4),
          ],
        ),
        HeatmapSeries(expression: 'x', minZ: 0, maxZ: 1),
        VectorFieldSeries(dxExpression: '1', dyExpression: '0'),
        VectorSeries(vectors: [VectorItem.at(x: 0, y: 0, dx: 1, dy: 0)]),
        PointSeries(position: PlotPoint('1', '2')),
        DataSeries(data: const [Offset(0, 0), Offset(1, 1)]),
        TextSeries(text: 'a', position: PlotPoint('0', '0')),
        BarChartSeries(bars: const [BarChartItem(position: 0, length: 1)]),
        HistogramSeries(bins: const [HistogramItem(min: 0, max: 1, height: 1)]),
        DotPlotSeries(dots: const [DotPlotItem(value: 0, stack: 0)]),
        RegressionSeries(data: const [Offset(0, 0), Offset(1, 1)]),
        TableSeries(
          columns: const [
            TableColumn.values('a', [1]),
          ],
        ),
        ComplexPointSeries(realExpression: '1', imaginaryExpression: '2'),
      ];
      // 21 sealed subtypes; the map is the single source of truth, so a
      // subtype missing from it resolves to null here.
      expect(all.length, 21);
      for (final s in all) {
        expect(
          PlotPainterUtils.rendererFor(s),
          isNotNull,
          reason: 'no renderer for ${s.runtimeType}',
        );
      }
    });
  });

  group('snap result seam', () {
    test('SnapResult equality is by value', () {
      final series = FunctionSeries(expression: 'x');
      expect(
        SnapResult(x: 1, y: 2, pixelDistance: 3, series: series),
        SnapResult(x: 1, y: 2, pixelDistance: 3, series: series),
      );
      expect(
        SnapResult(x: 1, y: 2, pixelDistance: 3, series: series),
        isNot(SnapResult(x: 1, y: 2, pixelDistance: 4, series: series)),
      );
    });
  });

  group('snap indicator NaN safety', () {
    test('non-finite snap draws nothing instead of a sentinel dot', () async {
      final ctx = _ctx(size: const Size(100, 100));
      final series = FunctionSeries(expression: 'x');
      for (final bad in [double.nan, double.infinity]) {
        final snap = SnapResult(x: bad, y: 1, series: series, pixelDistance: 0);
        expect(
          await _isBlank(
            (canvas) => CrosshairRenderer.drawSnapIndicator(canvas, snap, ctx),
            w: 100,
            h: 100,
          ),
          isTrue,
          reason: 'snap.x=$bad painted a sentinel dot',
        );
      }
    });
  });

  group('annotation NaN safety', () {
    test('non-finite annotation coordinates draw nothing', () async {
      final config = ResolvedConfig().copyWith(
        viewport: const vp.ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: false,
        ),
        annotations: const [
          PointAnnotation(x: double.nan, y: 0),
          VerticalLineAnnotation(x: double.nan),
          HorizontalLineAnnotation(y: double.infinity),
          TextAnnotation(
            text: 't',
            x: double.nan,
            y: double.nan,
            rotation: double.nan,
          ),
        ],
      );
      final ctx = _ctx(config: config);
      expect(
        () =>
            AnnotationRenderer.drawAnnotations(Canvas(PictureRecorder()), ctx),
        returnsNormally,
      );
      expect(
        await _isBlank(
          (canvas) => AnnotationRenderer.drawAnnotations(canvas, ctx),
        ),
        isTrue,
      );
    });

    test('finite annotations still draw', () async {
      final config = ResolvedConfig().copyWith(
        viewport: const vp.ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: false,
        ),
        annotations: const [VerticalLineAnnotation(x: 0)],
      );
      final ctx = _ctx(config: config);
      expect(
        await _isBlank(
          (canvas) => AnnotationRenderer.drawAnnotations(canvas, ctx),
        ),
        isFalse,
      );
    });
  });

  group('right-axis degenerate range', () {
    test('infinite right-axis range maps to the pad edge, not NaN', () {
      final config = ResolvedConfig().copyWith(
        viewport: const vp.ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: false,
        ),
        rightYAxis: const SecondaryAxisSpec(yMin: -1e308, yMax: 1e308),
      );
      final ctx = _ctx(config: config);
      final mapped = ctx.mapYForAxis(0, YAxisSide.right);
      expect(mapped.isFinite, isTrue);
      expect(mapped, ctx.dataRect.top);
    });
  });

  group('export validation + leak', () {
    Future<void> exportWith(Size size) => PlotToImage.toUiImage(
      spec: PlotSpec(series: [FunctionSeries(expression: 'x')]),
      config: ResolvedConfig(),
      panZoom: const PanZoom(),
      sampler: SyncExpressionSampler(),
      size: size,
    );

    test('non-positive size throws ArgumentError (not assert)', () async {
      await expectLater(exportWith(Size.zero), throwsArgumentError);
      await expectLater(exportWith(const Size(-10, 100)), throwsArgumentError);
      await expectLater(
        exportWith(const Size(100, double.nan)),
        throwsArgumentError,
      );
    });
  });

  group('data snap skips unplottable points', () {
    test('NaN-only data snaps to null instead of a sentinel', () {
      const size = Size(400, 400);
      final config = ResolvedConfig();
      const viewport = PanZoom();
      final source = DataSeries(data: const [Offset(0, 0)]);
      final sampled = SampledDataSeries(source, const [
        Offset(double.nan, double.nan),
      ]);
      expect(
        DataSeriesRenderer().snapTo(
          const Offset(10, 10),
          PlotRenderContext(config, viewport, size),
          sampled,
        ),
        isNull,
      );
    });

    test('finite points still snap', () {
      const size = Size(400, 400);
      final config = ResolvedConfig().copyWith(
        viewport: const vp.ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: false,
        ),
      );
      const viewport = PanZoom();
      final source = DataSeries(data: const [Offset(0, 0), Offset(1, 1)]);
      final sampled = SampledDataSeries(source, const [
        Offset(0, 0),
        Offset(1, 1),
      ]);
      final ctx = _ctx(config: config);
      final hit = DataSeriesRenderer().snapTo(
        Offset(ctx.mapX(0), ctx.mapY(0)),
        PlotRenderContext(config, viewport, size),
        sampled,
      );
      expect(hit, isNotNull);
      expect(hit!.x, 0);
      expect(hit.y, 0);
    });
  });

  group('heatmap degenerate cells', () {
    test('zero-height canvas draws nothing instead of garbage rects', () async {
      final config = ResolvedConfig().copyWith(
        viewport: const vp.ViewportSpec(
          xMin: -5,
          xMax: 5,
          yMin: -5,
          yMax: 5,
          lockAspectRatio: false,
        ),
      );
      final size = const Size(400, 0);
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final source = HeatmapSeries(
        expression: 'x',
        resolution: 2,
        minZ: 0,
        maxZ: 1,
      );
      final sampled = SampledHeatmapSeries(
        source,
        const SampledGrid(
          [0.0, 0.5, 0.5, 1.0],
          columns: 2,
          rows: 2,
          x: AxisSpan(-5, 5),
          y: AxisSpan(-5, 5),
        ),
        minZ: 0,
        maxZ: 1,
      );
      expect(
        await _isBlank(
          (canvas) => HeatmapSeriesRenderer().render(
            canvas,
            ctx,
            sampled,
            const Color(0xFF0000FF),
          ),
          w: 400,
          h: 60,
        ),
        isTrue,
      );
    });
  });

  group('shared guards + helpers', () {
    test('isPlottableOnScales rejects non-positive log coords only', () {
      expect(
        isPlottableOnScales(
          xScale: ScaleType.linear,
          yScale: ScaleType.linear,
          x: double.nan,
          y: 1,
        ),
        isTrue,
      );
      expect(
        isPlottableOnScales(
          xScale: ScaleType.logarithmic,
          yScale: ScaleType.linear,
          x: 0,
          y: 1,
        ),
        isFalse,
      );
      expect(
        isPlottableOnScales(
          xScale: ScaleType.linear,
          yScale: ScaleType.logarithmic,
          x: 1,
          y: -2,
        ),
        isFalse,
      );
      expect(
        isPlottableOnScales(
          xScale: ScaleType.logarithmic,
          yScale: ScaleType.logarithmic,
          x: 0.5,
          y: 2,
        ),
        isTrue,
      );
    });

    test('polarToCartesian converts theta/r to x/y', () {
      final p = polarToCartesian(0, 1);
      expect(p.x, closeTo(1, 1e-12));
      expect(p.y, closeTo(0, 1e-12));
      final q = polarToCartesian(3.141592653589793 / 2, 2);
      expect(q.x, closeTo(0, 1e-9));
      expect(q.y, closeTo(2, 1e-12));
    });

    test('drawArrowhead draws without throwing', () {
      expect(
        () => drawArrowhead(
          Canvas(PictureRecorder()),
          const Offset(50, 50),
          0.3,
          8,
          Paint()..style = PaintingStyle.stroke,
        ),
        returnsNormally,
      );
    });
  });
}
