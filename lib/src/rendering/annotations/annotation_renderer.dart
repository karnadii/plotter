import 'package:material_ui/material_ui.dart';

import '../drawing/halo_text.dart';
import '../../annotation/plot_annotation.dart';
import '../../core/label_layout_cache.dart';
import '../../core/enums.dart';
import '../../core/canvas_rotation.dart';
import 'annotation_guards.dart';
import '../painters/paint_cache.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';

/// Paints [PlotAnnotation]s on top of the series.
///
/// Supports the four annotation kinds
/// ([VerticalLineAnnotation], [HorizontalLineAnnotation],
/// [PointAnnotation], [TextAnnotation]). Stateless.
///
/// Labels are skipped when they would overlap a previously drawn
/// label (collision avoidance). The underlying mark — point, line,
/// or text — is always drawn; only the *label text* is suppressed.
/// Configure via [PlotTheme] (see [PlotTheme.skipOverlappingAnnotationLabels]).
class AnnotationRenderer {
  /// Renders every annotation in `ctx.config.annotations` in
  /// declaration order. Skips overlapping *labels* (the mark
  /// is always drawn) when [PlotTheme.skipOverlappingAnnotationLabels]
  /// is enabled.
  static void drawAnnotations(Canvas canvas, PlotRenderContext ctx) {
    // Track the bounding rectangles of already-drawn labels so we
    // can suppress overlap. Padding of 2 px on each side gives a
    // small visual gap so labels that "just touch" don't render
    // back-to-back.
    final placed = <Rect>[];
    const pad = 2.0;
    final skipOverlap = ctx.config.theme.skipOverlappingAnnotationLabels;

    for (final annotation in ctx.config.annotations) {
      // Per-plot painters win over the built-in canvas path.
      final localPainter =
          ctx.config.renderers.annotations[annotation.runtimeType];
      if (localPainter != null) {
        // Isolate canvas state and failures: a host painter must not corrupt
        // later chrome layers or abort the whole annotation pass.
        canvas.save();
        try {
          localPainter(canvas, ctx, annotation);
        } catch (error, stack) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'plotter',
              context: ErrorDescription(
                'while painting custom annotation ${annotation.runtimeType}',
              ),
            ),
          );
        } finally {
          canvas.restore();
        }
        continue;
      }
      switch (annotation) {
        case PointAnnotation(
          :final x,
          :final y,
          :final radius,
          :final color,
          :final label,
          :final labelStyle,
        ):
          _drawPointAnnotation(
            canvas,
            ctx,
            x: x,
            y: y,
            radius: radius,
            color: color,
            label: label,
            labelStyle: labelStyle,
            placed: placed,
            skipOverlap: skipOverlap,
            pad: pad,
          );
        case VerticalLineAnnotation(
          :final x,
          :final color,
          :final lineWidth,
          :final dashPattern,
          :final label,
          :final labelStyle,
        ):
          _drawVerticalLine(
            canvas,
            ctx,
            x: x,
            color: color,
            lineWidth: lineWidth,
            dashPattern: dashPattern,
            label: label,
            labelStyle: labelStyle,
            placed: placed,
            skipOverlap: skipOverlap,
            pad: pad,
          );
        case HorizontalLineAnnotation(
          :final y,
          :final color,
          :final lineWidth,
          :final dashPattern,
          :final label,
          :final labelStyle,
        ):
          _drawHorizontalLine(
            canvas,
            ctx,
            y: y,
            color: color,
            lineWidth: lineWidth,
            dashPattern: dashPattern,
            label: label,
            labelStyle: labelStyle,
            placed: placed,
            skipOverlap: skipOverlap,
            pad: pad,
          );
        case TextAnnotation(
          :final x,
          :final y,
          :final text,
          :final offset,
          :final rotation,
          :final color,
          :final textStyle,
        ):
          _drawTextAnnotation(
            canvas,
            ctx,
            x: x,
            y: y,
            text: text,
            offset: offset,
            rotation: rotation,
            color: color,
            textStyle: textStyle,
            placed: placed,
            skipOverlap: skipOverlap,
            pad: pad,
          );
        case LatexAnnotation():
          // Drawn by LatexAnnotationLayer from `annotations` (widget path,
          // needs a `latexBuilder`); nothing to draw on the canvas.
          break;
        default:
          // A host-defined kind with no per-plot painter: nothing to draw.
          break;
      }
    }
  }

  /// Returns true if [candidate] overlaps any rectangle in [placed]
  /// (with [pad] extra on every side). Appends [candidate] to
  /// [placed] when no overlap is detected.
  static bool _claimRect(List<Rect> placed, Rect candidate, double pad) =>
      AnnotationPaintGuards.claimRect(placed, candidate, pad) == null;

  static void _drawPointAnnotation(
    Canvas canvas,
    PlotRenderContext ctx, {
    required double x,
    required double y,
    required double radius,
    required Color? color,
    required String? label,
    required TextStyle? labelStyle,
    required List<Rect> placed,
    required bool skipOverlap,
    required double pad,
  }) {
    if (!x.isFinite || !y.isFinite) return;
    // Log axes cannot show non-positive coordinates — skip instead of
    // parking at the sentinel edge (mirrors TextSeriesRenderer).
    if (ctx.config.scale.xScale == ScaleType.logarithmic && x <= 0) return;
    if (ctx.config.scale.yScale == ScaleType.logarithmic && y <= 0) return;
    final resolvedColor = color ?? ctx.config.theme.annotationColor;
    final cx = ctx.mapX(x);
    final cy = ctx.mapY(y);

    if (cx < -radius ||
        cx > ctx.size.width + radius ||
        cy < -radius ||
        cy > ctx.size.height + radius) {
      return;
    }

    final paint = PaintCache.instance.get('annotation.fill', Paint.new)
      ..color = resolvedColor
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(cx, cy), radius, paint);

    final strokePaint = PaintCache.instance.get('annotation.stroke', Paint.new)
      ..color = resolvedColor.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(Offset(cx, cy), radius, strokePaint);

    if (label != null) {
      final tp = LabelLayoutCache.instance.acquire(
        label,
        ctx.config.textStyle(
          style: labelStyle,
          color: resolvedColor,
          fontWeight: FontWeight.w500,
        ),
      );

      final origin = Offset(cx - tp.width / 2, cy - radius - tp.height - 4);
      if (skipOverlap && _claimRect(placed, origin & tp.size, pad)) {
        return;
      }
      paintTextWithHalo(canvas, tp, origin, ctx.config.theme.backgroundColor);
    }
  }

  static void _drawVerticalLine(
    Canvas canvas,
    PlotRenderContext ctx, {
    required double x,
    required Color? color,
    required double? lineWidth,
    required List<double>? dashPattern,
    required String? label,
    required TextStyle? labelStyle,
    required List<Rect> placed,
    required bool skipOverlap,
    required double pad,
  }) {
    if (!x.isFinite) return;
    if (ctx.config.scale.xScale == ScaleType.logarithmic && x <= 0) return;
    final resolvedColor = color ?? ctx.config.theme.annotationColor;
    final cx = ctx.mapX(x);

    if (cx < 0 || cx > ctx.size.width) return;

    final paint = PaintCache.instance.get('annotation.line', Paint.new)
      ..color = resolvedColor
      ..strokeWidth = lineWidth ?? 1.5
      ..style = PaintingStyle.stroke;

    if (dashPattern != null && dashPattern.isNotEmpty) {
      final path = Path()
        ..moveTo(cx, ctx.dataRect.top)
        ..lineTo(cx, ctx.dataRect.bottom);
      canvas.drawPath(dashPath(path, dashPattern), paint);
    } else {
      canvas.drawLine(
        Offset(cx, ctx.dataRect.top),
        Offset(cx, ctx.dataRect.bottom),
        paint,
      );
    }

    if (label != null) {
      final tp = LabelLayoutCache.instance.acquire(
        label,
        ctx.config.textStyle(
          style: labelStyle,
          color: resolvedColor,
          fontWeight: FontWeight.w500,
        ),
      );

      final origin = Offset(cx + 4, ctx.dataRect.top + 4);
      if (skipOverlap && _claimRect(placed, origin & tp.size, pad)) {
        return;
      }
      paintTextWithHalo(canvas, tp, origin, ctx.config.theme.backgroundColor);
    }
  }

  static void _drawHorizontalLine(
    Canvas canvas,
    PlotRenderContext ctx, {
    required double y,
    required Color? color,
    required double? lineWidth,
    required List<double>? dashPattern,
    required String? label,
    required TextStyle? labelStyle,
    required List<Rect> placed,
    required bool skipOverlap,
    required double pad,
  }) {
    if (!y.isFinite) return;
    if (ctx.config.scale.yScale == ScaleType.logarithmic && y <= 0) return;
    final resolvedColor = color ?? ctx.config.theme.annotationColor;
    final cy = ctx.mapY(y);

    if (cy < 0 || cy > ctx.size.height) return;

    final paint = PaintCache.instance.get('annotation.line', Paint.new)
      ..color = resolvedColor
      ..strokeWidth = lineWidth ?? 1.5
      ..style = PaintingStyle.stroke;

    if (dashPattern != null && dashPattern.isNotEmpty) {
      final path = Path()
        ..moveTo(ctx.dataRect.left, cy)
        ..lineTo(ctx.dataRect.right, cy);
      canvas.drawPath(dashPath(path, dashPattern), paint);
    } else {
      canvas.drawLine(
        Offset(ctx.dataRect.left, cy),
        Offset(ctx.dataRect.right, cy),
        paint,
      );
    }

    if (label != null) {
      final tp = LabelLayoutCache.instance.acquire(
        label,
        ctx.config.textStyle(
          style: labelStyle,
          color: resolvedColor,
          fontWeight: FontWeight.w500,
        ),
      );

      final origin = Offset(ctx.dataRect.left + 4, cy - tp.height - 4);
      if (skipOverlap && _claimRect(placed, origin & tp.size, pad)) {
        return;
      }
      paintTextWithHalo(canvas, tp, origin, ctx.config.theme.backgroundColor);
    }
  }

  static void _drawTextAnnotation(
    Canvas canvas,
    PlotRenderContext ctx, {
    required double x,
    required double y,
    required String text,
    required Offset offset,
    required double rotation,
    required Color? color,
    required TextStyle? textStyle,
    required List<Rect> placed,
    required bool skipOverlap,
    required double pad,
  }) {
    if (!x.isFinite || !y.isFinite) return;
    // Log axes cannot show non-positive coordinates; non-finite
    // offset/rotation poison the canvas transform (mirrors
    // TextSeriesRenderer).
    if (ctx.config.scale.xScale == ScaleType.logarithmic && x <= 0) return;
    if (ctx.config.scale.yScale == ScaleType.logarithmic && y <= 0) return;
    if (!offset.dx.isFinite || !offset.dy.isFinite || !rotation.isFinite) {
      return;
    }
    final resolvedColor = color ?? ctx.config.theme.annotationColor;
    final cx = ctx.mapX(x);
    final cy = ctx.mapY(y);

    final tp = LabelLayoutCache.instance.acquire(
      text,
      ctx.config.textStyle(style: textStyle, color: resolvedColor),
    );

    final origin = Offset(cx + offset.dx, cy + offset.dy);
    // TextAnnotation.text is the mark itself (there is no separate
    // `label`), so it is always drawn — collision avoidance only
    // suppresses secondary labels on points/lines. We still reserve
    // the rect so subsequent *labels* avoid overlapping this text.
    if (skipOverlap) {
      placed.add(origin & tp.size);
    }

    // Rotation pivot = the world anchor + the user-supplied offset.
    // Same pivot for every annotation type — see [rotateAround] in
    // `lib/src/widgets/rotation.dart`.
    final pivot = Offset(cx + offset.dx, cy + offset.dy);
    rotateAround(canvas, pivot, rotation, () {
      paintTextWithHalo(
        canvas,
        tp,
        Offset(0, -tp.height / 2),
        ctx.config.theme.backgroundColor,
      );
    });
  }
}
