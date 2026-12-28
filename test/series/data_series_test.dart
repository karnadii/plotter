// Renderer-contract guard tests for the data-like series renderers:
// * filled must not close the stroked DataSeries outline;
//   * TableSeries listColors must inherit the painter's selection dimming;
//   * ComplexPointSeries must defensively copy its mutable expression lists;
//   * DotPlotSeries must skip stack level 0 (y = 0) on a log Y axis.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/config/viewport_spec.dart' as vp;
import 'package:plotter/src/rendering/series_renderers/data_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/dotplot_series_renderer.dart';
import 'package:plotter/src/rendering/series_renderers/table_series_renderer.dart';

Future<ui.Image> _renderToImage(
  Size size,
  void Function(Canvas canvas) paint,
) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(
    size.width.toInt(),
    size.height.toInt(),
  );
  addTearDown(image.dispose);
  return image;
}

Future<Uint8List> _rgba(ui.Image image) async =>
    (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer
        .asUint8List();

int _maxAlpha(Uint8List bytes) {
  var max = 0;
  for (var i = 3; i < bytes.length; i += 4) {
    if (bytes[i] > max) max = bytes[i];
  }
  return max;
}

/// Largest alpha in a small square around [center] (in canvas pixels).
int _maxAlphaNear(Uint8List bytes, Size size, Offset center, {int radius = 3}) {
  final cx = center.dx.round();
  final cy = center.dy.round();
  final width = size.width.toInt();
  final height = size.height.toInt();
  var max = 0;
  for (var y = cy - radius; y <= cy + radius; y++) {
    for (var x = cx - radius; x <= cx + radius; x++) {
      if (x < 0 || y < 0 || x >= width || y >= height) continue;
      final alpha = bytes[(y * width + x) * 4 + 3];
      if (alpha > max) max = alpha;
    }
  }
  return max;
}

void main() {
  group('DataSeries renderer contracts', () {
    test('filled does not close the stroked outline', () async {
      const size = Size(200, 200);
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(
          xMin: -1,
          xMax: 3,
          yMin: -1,
          yMax: 3,
          lockAspectRatio: false,
        ),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      // Triangle with an explicit horizontal closing edge C -> A at y = 0.
      // The polyline A -> B -> C never visits y = 0 except at the endpoints,
      // so any stroke at the edge midpoint must come from a spurious close.
      const points = [Offset(0, 0), Offset(1, 2), Offset(2, 0)];

      Future<int> closingEdgeAlpha({
        required bool filled,
        required bool closed,
      }) async {
        final series = DataSeries(
          data: points,
          showLines: true,
          showPoints: false,
          filled: filled,
          closed: closed,
          // Invisible fill: only the stroke can contribute pixels.
          style: const SeriesStyle(
            fillColor: Colors.transparent,
            fillOpacity: 0.0,
          ),
        );
        final image = await _renderToImage(size, (canvas) {
          DataSeriesRenderer().render(
            canvas,
            ctx,
            SampledDataSeries(series, points),
            Colors.red,
          );
        });
        return _maxAlphaNear(
          await _rgba(image),
          size,
          Offset(ctx.mapX(1), ctx.mapY(0)),
        );
      }

      // Control: `closed: true` really does stroke the closing edge.
      expect(
        await closingEdgeAlpha(filled: false, closed: true),
        greaterThan(200),
        reason: 'closed=true must stroke the last->first segment',
      );
      // filled is independent of `closed`: no closing stroke.
      expect(
        await closingEdgeAlpha(filled: true, closed: false),
        lessThan(40),
        reason: 'filled must not close the stroked outline',
      );
    });
  });

  group('TableSeries renderer contracts', () {
    test('listColors inherit the pre-applied selection dimming', () async {
      const size = Size(200, 200);
      final config = ResolvedConfig(
        viewport: const vp.ViewportSpec(
          xMin: -1,
          xMax: 4,
          yMin: -1,
          yMax: 4,
          lockAspectRatio: false,
        ),
      );
      final ctx = PlotRenderContext(config, const PanZoom(), size);
      final series = TableSeries(
        columns: const [
          TableColumn.values('a', [1, 2, 3]),
        ],
        showLines: true,
        showPoints: true,
        style: const SeriesStyle(listColors: [Colors.red]),
      );
      final sampled = SampledTableSeries(series, const [
        SampledTableColumn('a', [1.0, 2.0, 3.0]),
      ]);
      final image = await _renderToImage(size, (canvas) {
        TableSeriesRenderer().render(
          canvas,
          ctx,
          sampled,
          const Color(0x400000FF),
        );
      });
      final maxAlpha = _maxAlpha(await _rgba(image));

      expect(maxAlpha, greaterThan(0));
      expect(
        maxAlpha,
        lessThan(120),
        reason: 'list color must be dimmed by color.a, not painted opaque',
      );
    });
  });

  group('ComplexPointSeries contracts', () {
    test('expression lists are defensively copied', () {
      final real = <String>['a'];
      final imaginary = <String>['b'];
      final series = ComplexPointSeries.family(
        realExpressions: real,
        imaginaryExpressions: imaginary,
      );

      real.add('c');
      imaginary[0] = 'z';

      expect(series.realExpressions, ['a']);
      expect(series.imaginaryExpressions, ['b']);
    });
  });

  group('DotPlotSeries renderer contracts', () {
    test('stack level 0 (y = 0) is skipped on a log Y axis', () async {
      const size = Size(200, 200);
      final series = DotPlotSeries(
        dots: const [DotPlotItem(value: 0, stack: 0)],
      );
      final sampled = SampledDotPlotSeries(series, series.dots);

      Future<int> maxAlphaFor(ResolvedConfig config) async {
        final ctx = PlotRenderContext(config, const PanZoom(), size);
        final image = await _renderToImage(size, (canvas) {
          DotPlotSeriesRenderer().render(canvas, ctx, sampled, Colors.red);
        });
        return _maxAlpha(await _rgba(image));
      }

      final linearConfig = ResolvedConfig(
        viewport: const vp.ViewportSpec(
          xMin: -1,
          xMax: 1,
          yMin: -1,
          yMax: 1,
          lockAspectRatio: false,
        ),
      );
      final logConfig = ResolvedConfig(
        viewport: const vp.ViewportSpec(
          xMin: -1,
          xMax: 1,
          yMin: 1e-240,
          yMax: 1e-220,
          lockAspectRatio: false,
        ),
        scale: ScaleSpec.logY,
      );

      // Control: the same dot at y = 0 is drawn on a linear Y axis.
      expect(
        await maxAlphaFor(linearConfig),
        greaterThan(200),
        reason: 'the test setup must render the dot on a linear Y axis',
      );
      // On log Y, y = 0 is unrepresentable and must be gated out rather than
      // clamped to the -230 sentinel and streaked into the plot.
      expect(
        await maxAlphaFor(logConfig),
        0,
        reason: 'stack level 0 must be skipped on a log Y axis',
      );
    });
  });
}
