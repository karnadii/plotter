import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../frame/plot_frame.dart';
import '../interfaces/series_renderer.dart';
import '../plot_render_context.dart';
import '../../core/enums.dart';
import '../../core/guards.dart';

/// Whether one math-space extent corner is representable on the active scales.
bool _cornerPlottable(
  double cornerX,
  double cornerY,
  ScaleType xScale,
  ScaleType yScale,
) =>
    cornerX.isFinite &&
    cornerY.isFinite &&
    isPlottableOnScales(xScale: xScale, yScale: yScale, x: cornerX, y: cornerY);

/// Whether all four corners of an image's math-space extent are plottable.
///
/// On a log axis a non-positive corner hits the `-230` sentinel in
/// `mapX`/`mapY`, so the edge-difference pixel extent explodes to tens of
/// thousands of pixels. Checking every corner — not just the center —
/// keeps a positive center with a non-positive edge from stretching across
/// the whole plot.
bool _imageExtentPlottable(
  double x,
  double y,
  double width,
  double height,
  ScaleType xScale,
  ScaleType yScale,
) {
  final left = x - width / 2;
  final right = x + width / 2;
  final bottom = y - height / 2;
  final top = y + height / 2;
  return _cornerPlottable(left, bottom, xScale, yScale) &&
      _cornerPlottable(left, top, xScale, yScale) &&
      _cornerPlottable(right, bottom, xScale, yScale) &&
      _cornerPlottable(right, top, xScale, yScale);
}

/// Renders [ImageSeries] by drawing its [ui.Image] anchored at (x, y) in
/// math coordinates, scaled to the series width/height and rotated as configured.
class ImageSeriesRenderer extends SeriesRenderer {
  // Cached paints — renderers are singletons and Flutter's render pipeline is
  // single-threaded. The draw paint is immutable; the layer paint's color is
  // refreshed for the current opacity instead of allocating a Paint per frame.
  final _drawPaint = Paint()
    ..isAntiAlias = true
    ..filterQuality = FilterQuality.high;
  final _layerPaint = Paint();

  /// Paints the series image onto [canvas] at the resolved pixel center with
  /// the configured opacity and rotation.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color assignedColor,
  ) {
    if (sampled is! SampledImageSeries) {
      assert(false, 'ImageSeriesRenderer received invalid series: $sampled');
      return;
    }

    final series = sampled.source as ImageSeries;

    // Only render if image is loaded
    if (series.image == null) return;

    // Opacity composes the dedicated field with the style override
    // (every other renderer folds style.opacity via applyOpacity).
    // NaN opacity would draw opaque; clamp the composed value.
    final double opacity = (series.opacity * (series.style?.opacity ?? 1.0))
        .clamp(0.0, 1.0)
        .toDouble();
    if (!(opacity > 0)) return;

    // Degenerate dimensions produce a degenerate dstRect that throws.
    if (!series.width.isFinite ||
        !series.height.isFinite ||
        series.width <= 0 ||
        series.height <= 0) {
      return;
    }

    // A failed expression parks at the pad edge via mapX/mapY instead
    // of rendering — skip like the text renderer does. The extent guard
    // also rejects non-positive edges on log axes: a positive center with
    // `x - width / 2 <= 0` would hit the -230 sentinel on that edge and
    // blow the pixel extent up to the whole plot.
    if (!sampled.isDefined) return;
    final x = sampled.center.dx;
    final y = sampled.center.dy;
    if (!x.isFinite || !y.isFinite) return;
    if (!_imageExtentPlottable(
      x,
      y,
      series.width,
      series.height,
      ctx.config.scale.xScale,
      ctx.config.scale.yScale,
    )) {
      return;
    }

    final xCenter = ctx.mapX(x);
    final yCenter = ctx.mapYForAxis(y, series.yAxis);

    // Compute pixel width/height using math coordinates
    final leftX = ctx.mapX(x - series.width / 2);
    final rightX = ctx.mapX(x + series.width / 2);
    final pixelWidth = (rightX - leftX).abs();

    final bottomY = ctx.mapYForAxis(y - series.height / 2, series.yAxis);
    final topY = ctx.mapYForAxis(y + series.height / 2, series.yAxis);
    final pixelHeight = (bottomY - topY).abs();

    final image = series.image!;
    final srcRect = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dstRect = Rect.fromCenter(
      center: Offset(0, 0),
      width: pixelWidth,
      height: pixelHeight,
    );

    canvas.save();
    canvas.translate(xCenter, yCenter);
    if (series.rotation != 0.0) {
      canvas.rotate(series.rotation);
    }

    if (opacity < 1.0) {
      _layerPaint.color = Color.fromRGBO(0, 0, 0, opacity);
      // Unrotated bounds would clip rotated corners — pass null so the
      // layer covers the transformed content.
      canvas.saveLayer(
        series.rotation != 0.0
            ? null
            : Rect.fromLTWH(
                -pixelWidth / 2,
                -pixelHeight / 2,
                pixelWidth,
                pixelHeight,
              ),
        _layerPaint,
      );
    }

    canvas.drawImageRect(image, srcRect, dstRect, _drawPaint);

    if (opacity < 1.0) {
      canvas.restore();
    }
    canvas.restore();
  }
}
