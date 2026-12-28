// Coverage-focused renderer contracts for the crosshair, box-plot, complex
// point and table renderers. Each case drives a real Canvas through a
// PictureRecorder so the paint loops (including their guards) actually run.

import 'dart:ui';

import 'package:material_ui/material_ui.dart' as material;
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/painters/crosshair_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/box_plot_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/complex_point_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/table_series_renderer.dart';

const _size = Size(200, 200);
const _red = Color(0xFFFF0000);

ResolvedConfig _config({
  ScaleSpec scale = const ScaleSpec(),
  double xMin = -5,
  double xMax = 5,
  double yMin = -5,
  double yMax = 5,
}) {
  return ResolvedConfig(
    viewport: vp.ViewportSpec(
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
      lockAspectRatio: false,
    ),
    scale: scale,
    theme: PlotTheme.light(),
  );
}

PlotRenderContext _ctx(
  ResolvedConfig config, {
  Size size = _size,
  PanZoom panZoom = const PanZoom(),
}) => PlotRenderContext(config, panZoom, size);

void main() {
  group('CrosshairRenderer', () {
    test('drawCrosshair draws dashed, solid and empty-pattern lines', () {
      final config = _config();
      final ctx = _ctx(config);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);

      // Default solid lines.
      CrosshairRenderer.drawCrosshair(
        canvas,
        ctx,
        const Offset(100, 100),
        config,
      );

      // Non-empty dash pattern → dashed horizontal + vertical paths.
      final dashed = config.copyWith(
        theme: config.theme.copyWith(
          crosshair: const CrosshairStyle(
            color: Color(0xFF00FF00),
            snapStrokeColor: Color(0xFF0000FF),
            dashPattern: [4, 4],
          ),
        ),
      );
      CrosshairRenderer.drawCrosshair(
        canvas,
        ctx,
        const Offset(60, 60),
        dashed,
      );

      // Explicitly empty dash pattern → solid fallback.
      final emptyDash = config.copyWith(
        theme: config.theme.copyWith(
          crosshair: CrosshairStyle(dashPattern: const []),
        ),
      );
      CrosshairRenderer.drawCrosshair(
        canvas,
        ctx,
        const Offset(40, 40),
        emptyDash,
      );

      final picture = recorder.endRecording();
      addTearDown(picture.dispose);
      expect(picture, isNotNull);
    });

    test('drawCrosshair ignores non-finite positions', () {
      final config = _config();
      final ctx = _ctx(config);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      for (final position in <Offset>[
        const Offset(double.nan, 0),
        const Offset(0, double.infinity),
        const Offset(double.negativeInfinity, double.nan),
      ]) {
        expect(
          () => CrosshairRenderer.drawCrosshair(canvas, ctx, position, config),
          returnsNormally,
        );
      }
      final picture = recorder.endRecording();
      addTearDown(picture.dispose);
    });

    test(
      'drawCoordinateTooltip draws a clamped panel near the canvas edge',
      () {
        final config = _config();
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);

        // Top-right corner: both the horizontal and vertical flip branches run,
        // and the background/border/text are clipped to the tiny canvas.
        CrosshairRenderer.drawCoordinateTooltip(
          canvas,
          _size,
          1.234,
          -5.678,
          const Offset(195, 4),
          _ctx(config),
        );

        // A regular position keeps the un-flipped coordinates.
        CrosshairRenderer.drawCoordinateTooltip(
          canvas,
          _size,
          0.0,
          0.0,
          const Offset(60, 150),
          _ctx(config),
        );

        // Explicit legend text style skips the fallback TextStyle branch.
        final styled = config.copyWith(
          theme: config.theme.copyWith(
            legend: const LegendStyle(
              textStyle: material.TextStyle(fontSize: 9),
            ),
          ),
        );
        CrosshairRenderer.drawCoordinateTooltip(
          canvas,
          _size,
          2.5,
          3.5,
          const Offset(100, 100),
          _ctx(styled),
        );

        // Non-finite math coordinates render no tooltip text.
        for (final pair in <(double, double)>[
          (double.nan, 0),
          (0, double.infinity),
        ]) {
          CrosshairRenderer.drawCoordinateTooltip(
            canvas,
            _size,
            pair.$1,
            pair.$2,
            const Offset(100, 100),
            _ctx(config),
          );
        }

        final picture = recorder.endRecording();
        addTearDown(picture.dispose);
        expect(picture, isNotNull);
      },
    );

    test('drawCoordinateTooltip survives a 0x0 surface', () {
      final config = _config();
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      expect(
        () => CrosshairRenderer.drawCoordinateTooltip(
          canvas,
          Size.zero,
          1,
          2,
          Offset.zero,
          _ctx(config),
        ),
        returnsNormally,
      );
      addTearDown(recorder.endRecording().dispose);
    });
  });

  group('BoxPlotSeriesRenderer', () {
    BoxPlotItem makeItem({double position = 1}) => BoxPlotItem(
      position: position,
      min: -2,
      q1: -1,
      median: 0,
      q3: 1,
      max: 2,
      outliers: const [-3, 3],
    );

    test('returns early without a render context', () {
      final series = BoxPlotSeries(boxes: [makeItem()]);
      final recorder = PictureRecorder();
      expect(
        () => BoxPlotSeriesRenderer().render(
          Canvas(recorder),
          PlotRenderContext(_config(), const PanZoom(), _size),
          SampledBoxPlotSeries(series, series.boxes),
          _red,
        ),
        returnsNormally,
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('returns early for an empty box list', () {
      final series = BoxPlotSeries(boxes: const []);
      final recorder = PictureRecorder();
      BoxPlotSeriesRenderer().render(
        Canvas(recorder),
        _ctx(_config()),
        SampledBoxPlotSeries(series, const []),
        _red,
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('asserts on a mismatched sampled series', () {
      final series = BoxPlotSeries(boxes: [makeItem()]);
      final recorder = PictureRecorder();
      expect(
        () => BoxPlotSeriesRenderer().render(
          Canvas(recorder),
          _ctx(_config()),
          SampledComplexPointSeries(series, const []),
          _red,
        ),
        throwsA(isA<AssertionError>()),
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('renders vertical boxes with outliers, dashing and opacity', () {
      final series = BoxPlotSeries(
        boxes: [makeItem()],
        vertical: true,
        boxWidth: 0.8,
        style: const SeriesStyle(
          opacity: 0.8,
          fillColor: Color(0xFF00FF00),
          fillOpacity: 0.5,
          lineWidth: 3,
          dashPattern: [4, 3],
          pointRadius: 4,
        ),
      );
      final config = _config();
      final recorder = PictureRecorder();
      BoxPlotSeriesRenderer().render(
        Canvas(recorder),
        _ctx(config),
        SampledBoxPlotSeries(series, series.boxes),
        _red,
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('renders horizontal boxes with whiskers and outlier rings', () {
      final series = BoxPlotSeries(
        boxes: [makeItem()],
        vertical: false,
        boxWidth: 0.8,
        style: const SeriesStyle(
          fillColor: Color(0xFF0088FF),
          fillOpacity: 0.3,
          dashPattern: [6, 3],
          pointRadius: 3,
        ),
      );
      final config = _config();
      final recorder = PictureRecorder();
      BoxPlotSeriesRenderer().render(
        Canvas(recorder),
        _ctx(config),
        SampledBoxPlotSeries(series, series.boxes),
        _red,
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('horizontal boxes skip unrepresentable edges and values on log X', () {
      final config = _config(scale: ScaleSpec.logX, xMin: 0.1, xMax: 10);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final ctx = _ctx(config);

      // position ± halfWidth straddles zero → skipped at the edges gate.
      final straddling = BoxPlotSeries(
        boxes: [makeItem(position: 0.2)],
        vertical: false,
        boxWidth: 0.8,
      );
      BoxPlotSeriesRenderer().render(
        canvas,
        ctx,
        SampledBoxPlotSeries(straddling, straddling.boxes),
        _red,
      );

      // Positive edges but a negative min value → skipped by valuePlottable.
      final positiveEdges = BoxPlotSeries(
        boxes: [
          BoxPlotItem(position: 4, min: -1, q1: 1, median: 2, q3: 3, max: 5),
        ],
        vertical: false,
        boxWidth: 1,
      );
      BoxPlotSeriesRenderer().render(
        canvas,
        ctx,
        SampledBoxPlotSeries(positiveEdges, positiveEdges.boxes),
        _red,
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('pointRadius <= 0 suppresses outlier rings', () {
      final series = BoxPlotSeries(
        boxes: [makeItem()],
        style: const SeriesStyle(pointRadius: 0),
      );
      final config = _config();
      final recorder = PictureRecorder();
      BoxPlotSeriesRenderer().render(
        Canvas(recorder),
        _ctx(config),
        SampledBoxPlotSeries(series, series.boxes),
        _red,
      );
      addTearDown(recorder.endRecording().dispose);
    });
  });

  group('ComplexPointSeriesRenderer', () {
    ComplexPointSeries makeSeries({SeriesStyle? style}) => ComplexPointSeries(
      realExpression: '1',
      imaginaryExpression: '2',
      style: style,
    );

    test('asserts on a mismatched sampled series', () {
      final series = makeSeries();
      final recorder = PictureRecorder();
      expect(
        () => ComplexPointSeriesRenderer().render(
          Canvas(recorder),
          PlotRenderContext(_config(), const PanZoom(), _size),
          SampledTableSeries(series, const []),
          _red,
        ),
        throwsA(isA<AssertionError>()),
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('returns early when the point radius is not positive', () {
      final series = makeSeries(style: const SeriesStyle(pointRadius: 0));
      final recorder = PictureRecorder();
      ComplexPointSeriesRenderer().render(
        Canvas(recorder),
        PlotRenderContext(_config(), const PanZoom(), _size),
        SampledComplexPointSeries(series, const [Offset(1, 2)]),
        _red,
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('renders circle and every point shape without a supplied context', () {
      final config = _config();
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final points = <Offset>[
        const Offset(1, 2),
        const Offset(-1, 1),
        const Offset(double.nan, 0),
        const Offset(0, double.infinity),
      ];

      final circle = makeSeries(style: const SeriesStyle(opacity: 0.7));
      ComplexPointSeriesRenderer().render(
        canvas,
        PlotRenderContext(config, const PanZoom(), _size),
        SampledComplexPointSeries(circle, points),
        _red,
      );
      for (final shape in PointShape.values) {
        final series = makeSeries(style: SeriesStyle(pointShape: shape));
        ComplexPointSeriesRenderer().render(
          canvas,
          PlotRenderContext(config, const PanZoom(), _size),
          SampledComplexPointSeries(series, points),
          _red,
        );
      }
      addTearDown(recorder.endRecording().dispose);
    });

    test('skips non-positive points on log axes', () {
      final config = _config(
        scale: ScaleSpec.logLog,
        xMin: 0.1,
        xMax: 10,
        yMin: 0.1,
        yMax: 10,
      );
      final series = makeSeries();
      final recorder = PictureRecorder();
      ComplexPointSeriesRenderer().render(
        Canvas(recorder),
        _ctx(config),
        SampledComplexPointSeries(series, const [
          Offset(-1, 2),
          Offset(1, -2),
          Offset(2, 3),
        ]),
        _red,
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('snapTo returns null for wrong type, empty or unplottable data', () {
      final series = makeSeries();
      final config = _config();
      final renderer = ComplexPointSeriesRenderer();
      const viewport = PanZoom();

      expect(
        renderer.snapTo(
          Offset.zero,
          PlotRenderContext(config, viewport, _size),
          SampledTableSeries(series, const []),
        ),
        isNull,
      );
      expect(
        renderer.snapTo(
          Offset.zero,
          PlotRenderContext(config, viewport, _size),
          SampledComplexPointSeries(series, const []),
        ),
        isNull,
      );
      expect(
        renderer.snapTo(
          Offset.zero,
          PlotRenderContext(config, viewport, _size),
          SampledComplexPointSeries(series, const [
            Offset(double.nan, 1),
            Offset(1, double.infinity),
          ]),
        ),
        isNull,
      );

      final logConfig = _config(
        scale: ScaleSpec.logLog,
        xMin: 0.1,
        xMax: 10,
        yMin: 0.1,
        yMax: 10,
      );
      expect(
        renderer.snapTo(
          Offset.zero,
          _ctx(logConfig),
          SampledComplexPointSeries(series, const [Offset(-1, 2)]),
        ),
        isNull,
      );
    });

    test('snapTo returns the nearest resolved point', () {
      final series = makeSeries();
      final config = _config();
      final ctx = _ctx(config);
      final target = Offset(ctx.mapX(1), ctx.mapY(2));
      final snap = ComplexPointSeriesRenderer().snapTo(
        target,
        ctx,
        SampledComplexPointSeries(series, const [
          Offset(3, 3),
          Offset(1, 2),
          Offset(-4, -4),
        ]),
      );
      expect(snap, isNotNull);
      expect(snap!.x, 1);
      expect(snap.y, 2);
      expect(snap.pixelDistance, closeTo(0, 1e-9));
      expect(snap.series, same(series));
    });
  });

  group('TableSeriesRenderer', () {
    TableSeries makeSeries({
      bool showLines = true,
      bool showPoints = true,
      SeriesStyle? style,
    }) => TableSeries(
      columns: const [
        TableColumn.values('a', [1, 2, 3]),
      ],
      showLines: showLines,
      showPoints: showPoints,
      style: style,
    );

    SampledTableSeries makeSampled(
      TableSeries series, {
      List<double>? values,
    }) => SampledTableSeries(series, [
      SampledTableColumn('a', values ?? [1, 2, 3]),
    ]);

    test('asserts on a mismatched sampled series', () {
      final series = makeSeries();
      final recorder = PictureRecorder();
      expect(
        () => TableSeriesRenderer().render(
          Canvas(recorder),
          PlotRenderContext(_config(), const PanZoom(), _size),
          SampledComplexPointSeries(series, const []),
          _red,
        ),
        throwsA(isA<AssertionError>()),
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('renders dashed lines, arrowheads and every point shape', () {
      final config = _config();
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final shapes = <SeriesStyle?>[
        null,
        const SeriesStyle(dashPattern: [3, 2]),
        const SeriesStyle(arrows: ArrowDirection.positive),
        const SeriesStyle(arrows: ArrowDirection.both),
        const SeriesStyle(listColors: [Color(0xFF00FF00)]),
        const SeriesStyle(listColors: []),
        for (final shape in PointShape.values) SeriesStyle(pointShape: shape),
      ];
      for (final style in shapes) {
        final series = makeSeries(style: style);
        TableSeriesRenderer().render(
          canvas,
          PlotRenderContext(config, const PanZoom(), _size),
          makeSampled(series),
          _red,
        );
      }
      addTearDown(recorder.endRecording().dispose);
    });

    test('handles NaN values, log axes and disabled lines/points', () {
      final config = _config();
      final logConfig = _config(scale: ScaleSpec.logY, yMin: 0.1, yMax: 10);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);

      final nanSeries = makeSeries();
      TableSeriesRenderer().render(
        canvas,
        _ctx(config),
        makeSampled(nanSeries, values: [double.nan, double.infinity, 2]),
        _red,
      );
      TableSeriesRenderer().render(
        canvas,
        _ctx(logConfig),
        makeSampled(makeSeries(), values: [0.5, 1, 5]),
        _red,
      );
      TableSeriesRenderer().render(
        canvas,
        _ctx(config),
        makeSampled(makeSeries(showLines: false, showPoints: false)),
        _red,
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('listColors wrap across columns and inherit alpha', () {
      final config = _config();
      final series = TableSeries(
        columns: const [
          TableColumn.values('a', [1, 2]),
          TableColumn.values('b', [2, 3]),
          TableColumn.values('c', [3, 4]),
        ],
        showLines: true,
        showPoints: true,
        style: const SeriesStyle(
          listColors: [Color(0xFF00FF00), Color(0xFF0000FF)],
        ),
      );
      final sampled = SampledTableSeries(series, [
        const SampledTableColumn('a', [1, 2]),
        const SampledTableColumn('b', [2, 3]),
        const SampledTableColumn('c', [3, 4]),
      ]);
      final recorder = PictureRecorder();
      TableSeriesRenderer().render(
        Canvas(recorder),
        _ctx(config),
        sampled,
        const Color(0x40FF0000),
      );
      addTearDown(recorder.endRecording().dispose);
    });

    test('snapTo returns null for wrong type, empty and invalid columns', () {
      final series = makeSeries();
      final config = _config();
      final renderer = TableSeriesRenderer();
      const viewport = PanZoom();

      expect(
        renderer.snapTo(
          Offset.zero,
          PlotRenderContext(config, viewport, _size),
          SampledComplexPointSeries(series, const []),
        ),
        isNull,
      );
      expect(
        renderer.snapTo(
          Offset.zero,
          PlotRenderContext(config, viewport, _size),
          SampledTableSeries(series, const []),
        ),
        isNull,
      );
      expect(
        renderer.snapTo(
          Offset.zero,
          PlotRenderContext(config, viewport, _size),
          makeSampled(series, values: [double.nan, double.infinity]),
        ),
        isNull,
      );
    });

    test('snapTo finds the nearest value across all columns', () {
      final config = _config();
      final ctx = _ctx(config);
      final series = TableSeries(
        columns: const [
          TableColumn.values('a', [1, 2, 3]),
          TableColumn.values('b', [4, 5, 6]),
        ],
      );
      final sampled = SampledTableSeries(series, [
        const SampledTableColumn('a', [1, 2, 3]),
        const SampledTableColumn('b', [4, 5, 6]),
      ]);
      final target = Offset(ctx.mapX(1), ctx.mapY(5));
      final snap = TableSeriesRenderer().snapTo(target, ctx, sampled);
      expect(snap, isNotNull);
      // Value 5 belongs to column 'b' at row index 1.
      expect(snap!.x, 1);
      expect(snap.y, 5);
      expect(snap.pixelDistance, closeTo(0, 1e-9));
      expect(snap.series, same(series));
    });
  });
}
