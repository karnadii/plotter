import 'dart:typed_data';
import 'dart:ui' show VertexMode, Vertices;

import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../frame/plot_frame.dart';
import '../drawing/color_ramp.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../../core/constants.dart';

/// Quantized ramp: one Color per step instead of one Color.lerp per cell
/// (a high-resolution grid otherwise allocates ~131k Colors per paint).
List<Color> _buildHeatmapColorLut(List<Color> colors, int steps) =>
    List<Color>.generate(
      steps + 1,
      (i) => colorOnRamp(z: i / steps, minZ: 0, maxZ: 1, colors: colors),
    );

/// Renders [HeatmapSeries] as a grid of cells colored by sampled z-values.
class HeatmapSeriesRenderer extends SeriesRenderer {
  // Cached paint — safe to mutate because renderers are singletons
  // and Flutter's render pipeline is single-threaded and synchronous.
  final _paint = Paint();

  @override
  bool isBackdrop(SampledSeries sampled) => true;

  /// Paints every cell onto [canvas] in one call, mapping each z-value
  /// to a color through the series color ramp.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color assignedColor,
  ) {
    // A zero-size canvas maps every cell to the padding sentinel; drawing
    // the 1px expanded rects would paint garbage outside the plot.
    if (ctx.size.width <= 0 || ctx.size.height <= 0) return;
    if (sampled is! SampledHeatmapSeries) {
      assert(false, 'HeatmapSeriesRenderer received invalid series');
      return;
    }

    final series = sampled.source as HeatmapSeries;
    if (sampled.grid.values.isEmpty) return;

    final opacity = series.style?.opacity ?? 1.0;
    if (opacity <= 0) return;

    final minZ = sampled.minZ;
    final maxZ = sampled.maxZ;

    final SampledGrid(:columns, :rows, :values) = sampled.grid;
    // A sampler of the app's own could ask for more than fits in a frame.
    const most = HeatmapSeries.maxResolution;
    if (columns <= 0 || rows <= 0 || columns > most || rows > most) return;
    if (values.length != columns * rows) return;
    final colors = series.colors ?? PlotConstants.defaultHeatmapColors;
    if (colors.isEmpty) return;

    // Quantize once per paint rather than lerping a fresh Color per cell.
    const lutSteps = 256;
    final colorLut = [
      for (final c in _buildHeatmapColorLut(colors, lutSteps))
        PlotConstants.applyOpacity(c, opacity).toARGB32(),
    ];

    final xs = sampled.grid.x;
    final ys = sampled.grid.y;
    final columnX = [
      for (var i = 0; i <= columns; i++) ctx.mapX(xs.at(i / columns)),
    ];
    final rowY = [
      for (var i = 0; i <= rows; i++)
        ctx.mapYForAxis(ys.at(i / rows), series.yAxis),
    ];

    // Neighbouring cells share their corners in one triangle mesh. Separate
    // rectangles would leave hairlines between them, or darker stripes where
    // they overlap.
    final positions = Float32List(columns * rows * 12);
    final cellColors = Int32List(columns * rows * 6);
    var cells = 0;
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final z = values[row * columns + column];
        if (!z.isFinite) continue;
        final step = (rampPosition(z, minZ, maxZ) * lutSteps).round();
        final color = colorLut[step.clamp(0, lutSteps)];
        if (color >>> 24 == 0) continue;
        final left = columnX[column];
        final right = columnX[column + 1];
        final bottom = rowY[row];
        final top = rowY[row + 1];
        positions.setAll(cells * 12, [
          left, top, right, top, right, bottom, //
          left, top, right, bottom, left, bottom,
        ]);
        cellColors.fillRange(cells * 6, cells * 6 + 6, color);
        cells++;
      }
    }
    if (cells == 0) return;
    final mesh = Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(positions, 0, cells * 12),
      colors: Int32List.sublistView(cellColors, 0, cells * 6),
    );
    // BlendMode.dst takes the colors of the mesh and ignores the paint.
    canvas.drawVertices(mesh, BlendMode.dst, _paint);
    mesh.dispose();
  }
}
