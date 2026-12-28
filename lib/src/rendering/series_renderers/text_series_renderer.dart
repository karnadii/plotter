import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../core/enums.dart';
import '../../core/canvas_rotation.dart';
import '../../frame/plot_frame.dart';
import '../interfaces/series_renderer.dart';
import '../../core/label_layout_cache.dart';
import '../plot_render_context.dart';
import '../../core/constants.dart';

/// Renders [TextSeries] as canvas text, honoring alignment, offset, and rotation.
/// When the series sets `widgetOverlay: true`, this renderer is a no-op and the
/// widget overlay layer takes over.
class TextSeriesRenderer extends SeriesRenderer {
  /// Const constructor; the renderer carries no per-instance state.
  const TextSeriesRenderer();

  /// Paints the resolved text at the sampled (x, y) position with the series
  /// alignment, offset, opacity, and rotation applied.
  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color baseColor,
  ) {
    if (sampled is! SampledTextSeries) return;
    if (!sampled.x.isFinite || !sampled.y.isFinite) return;
    // Log axes cannot show non-positive coordinates — skip instead of
    // parking at the sentinel edge.
    if (ctx.config.scale.xScale == ScaleType.logarithmic && sampled.x <= 0) {
      return;
    }
    if (ctx.config.scale.yScale == ScaleType.logarithmic && sampled.y <= 0) {
      return;
    }

    final series = sampled.source as TextSeries;

    // Widget path takes over when the series opted in — skip the
    // canvas `TextPainter` so the raw LaTeX source doesn't bleed
    // through under the rendered formula (or under the
    // loading-state `SizedBox.shrink()`).
    if (series.widgetOverlay) return;

    // Non-finite offset/rotation/fontSize poison the canvas transform
    // (rotate(NaN)) or throw in layout — skip the label for the frame.
    // justify anchors left, matching the widget path.
    if (!series.offset.dx.isFinite ||
        !series.offset.dy.isFinite ||
        !series.rotation.isFinite ||
        !series.fontSize.isFinite ||
        series.fontSize <= 0) {
      return;
    }

    final cx = ctx.mapX(sampled.x) + series.offset.dx;
    final cy = ctx.mapYForAxis(sampled.y, series.yAxis) + series.offset.dy;

    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    // NaN would be clamped to fully opaque by applyOpacity — skip instead
    // of silently drawing an opaque label.
    if (!opacity.isFinite) return;
    final color = PlotConstants.applyOpacity(baseColor, opacity);

    final textStyle = ctx.config.textStyle(
      color: color,
      fontSize: series.fontSize,
      fontWeight: FontWeight.bold,
    );
    // resolvedText() may run substitutions; compute it once and route
    // measurement through the shared cache instead of a fresh TextPainter
    // per frame. textAlign is part of the cache key so multi-line labels
    // keep their alignment (TextDirection.ltr stays explicit in the cache).
    final textPainter = LabelLayoutCache.instance.acquire(
      series.resolvedText(
        localizeNumber: ctx.config.localizations.localizeNumber,
      ),
      textStyle,
      textAlign: series.textAlign,
    );

    double dx = cx;
    double dy = cy - textPainter.height / 2;

    switch (series.textAlign) {
      case TextAlign.center:
        dx = cx - textPainter.width / 2;
        break;
      case TextAlign.right:
      case TextAlign.end:
        dx = cx - textPainter.width;
        break;
      case TextAlign.left:
      case TextAlign.start:
      case TextAlign.justify:
        dx = cx;
        break;
    }

    // Rotation pivot = the world anchor (cx, cy) — the same point
    // textAlign anchors the text at. rotateAround translates to the
    // pivot first, so paint with pivot-relative coordinates.
    rotateAround(canvas, Offset(cx, cy), series.rotation, () {
      textPainter.paint(canvas, Offset(dx - cx, dy - cy));
    });
  }

  /// Text markers have no curve to snap to; always returns null.
  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) => null;
}
