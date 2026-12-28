import 'package:material_ui/material_ui.dart';

import '../resolved_config.dart';
import '../plot_render_context.dart';
import '../../core/constants.dart';
import '../../core/label_layout_cache.dart';
import 'paint_cache.dart';
import '../drawing/path_utils.dart';
import '../interfaces/series_renderer.dart';

/// Renderer for crosshair cursor and snap-to-curve indicator.
/// Paints the dashed crosshair lines that follow the mouse
/// cursor when [PlotInteraction.enableCrosshair] is `true`.
///
/// Stateless. Skips drawing when the mouse position is `null`
/// (cursor has left the plot).
class CrosshairRenderer {
  /// Draws the crosshair lines at the given canvas position, clipped to
  /// the context's data rect (not the raw style padding, which ignores
  /// runtime insets).
  static void drawCrosshair(
    Canvas canvas,
    PlotRenderContext ctx,
    Offset position,
    ResolvedConfig config,
  ) {
    if (!position.dx.isFinite || !position.dy.isFinite) return;
    final style = config.theme;
    final dataRect = ctx.dataRect;
    final dataLeft = dataRect.left;
    final dataRight = dataRect.right;
    final dataTop = dataRect.top;
    final dataBottom = dataRect.bottom;

    final paint = PaintCache.instance.get('crosshair.line', Paint.new)
      ..color = style.crosshair.color
      ..strokeWidth = style.crosshair.lineWidth
      ..style = PaintingStyle.stroke;

    if (style.crosshair.dashPattern != null &&
        style.crosshair.dashPattern!.isNotEmpty) {
      // Dashed horizontal line
      final hPath = Path()
        ..moveTo(dataLeft, position.dy)
        ..lineTo(dataRight, position.dy);
      canvas.drawPath(dashPath(hPath, style.crosshair.dashPattern!), paint);

      // Dashed vertical line
      final vPath = Path()
        ..moveTo(position.dx, dataTop)
        ..lineTo(position.dx, dataBottom);
      canvas.drawPath(dashPath(vPath, style.crosshair.dashPattern!), paint);
    } else {
      // Solid lines
      canvas.drawLine(
        Offset(dataLeft, position.dy),
        Offset(dataRight, position.dy),
        paint,
      );
      canvas.drawLine(
        Offset(position.dx, dataTop),
        Offset(position.dx, dataBottom),
        paint,
      );
    }
  }

  /// Draws a snap-to-curve indicator at the snapped position.
  static void drawSnapIndicator(
    Canvas canvas,
    SnapResult snapResult,
    PlotRenderContext ctx,
  ) {
    if (!snapResult.x.isFinite || !snapResult.y.isFinite) return;
    final cx = ctx.mapX(snapResult.x);
    final cy = ctx.mapYForAxis(snapResult.y, snapResult.series.yAxis);
    if (!cx.isFinite || !cy.isFinite) return;

    final paint = PaintCache.instance.get('crosshair.snap.fill', Paint.new)
      ..color = ctx.config.theme.crosshair.color
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(cx, cy), 4, paint);

    final strokePaint =
        PaintCache.instance.get('crosshair.snap.stroke', Paint.new)
          ..color = ctx.config.theme.crosshair.snapStrokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;

    canvas.drawCircle(Offset(cx, cy), 4, strokePaint);
  }

  /// Draws the coordinate tooltip near the crosshair position.
  static void drawCoordinateTooltip(
    Canvas canvas,
    Size size,
    double mathX,
    double mathY,
    Offset canvasPosition,
    PlotRenderContext ctx,
  ) {
    final config = ctx.config;
    // Non-finite coordinates would render as "NaN"/"Infinity" text.
    if (!mathX.isFinite || !mathY.isFinite) return;
    final text = ctx.formatPoint(mathX, mathY);

    final tp = LabelLayoutCache.instance.acquire(
      text,
      config.textStyle(
        style: config.theme.legend.textStyle,
        fontWeight: FontWeight.w500,
      ),
    );

    // Position tooltip near cursor, avoiding data area edges
    final pad = config.padding;
    final dataRight = size.width - pad.right - 4;
    final dataTop = pad.top + 4;

    double tooltipX = canvasPosition.dx + 12;
    double tooltipY = canvasPosition.dy - tp.height - 8;

    if (tooltipX + tp.width > dataRight) {
      tooltipX = canvasPosition.dx - tp.width - 12;
    }
    if (tooltipY < dataTop) {
      tooltipY = canvasPosition.dy + 12;
    }

    // Safety net: the clamp logic above doesn't always keep the
    // tooltip inside the canvas (e.g. on tiny viewports the rect
    // can't fit anywhere). Clip to canvas so nothing leaks past
    // the widget bounds.
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // Draw background
    final bgPaint = PaintCache.instance.get('crosshair.tooltip.bg', Paint.new)
      ..color = config.theme.legend.backgroundColor.withValues(
        alpha: config.theme.legend.opacity,
      )
      ..style = PaintingStyle.fill;

    final bgRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(tooltipX - 4, tooltipY - 2, tp.width + 8, tp.height + 4),
      Radius.circular(PlotConstants.legendCornerRadius),
    );

    canvas.drawRRect(bgRect, bgPaint);

    final borderPaint =
        PaintCache.instance.get('crosshair.tooltip.border', Paint.new)
          ..color = config.theme.legend.borderColor
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke;

    canvas.drawRRect(bgRect, borderPaint);

    tp.paint(canvas, Offset(tooltipX, tooltipY));

    canvas.restore();
  }
}
