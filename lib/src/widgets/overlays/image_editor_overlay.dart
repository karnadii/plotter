import 'package:material_ui/material_ui.dart';

import '../../core/enums.dart';
import '../../core/guards.dart';
import '../../l10n/plot_localizations.dart';
import '../../rendering/plot_render_context.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../../state/drag_constraint.dart';
import '../movable_handle.dart';

/// Whether one math-space extent corner is representable on the active scales.
/// Mirrors the renderer's predicate so the drag body cannot outlive the image.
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
/// Mirrors `ImageSeriesRenderer._imageExtentPlottable`: a non-positive corner
/// on a log axis hits the -230 sentinel and makes the body ~57 000 px wide.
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

/// Translucent overlay that draws a draggable body on top of every
/// [ImageSeries] whose `interactive` flag is set.
///
/// The body sits in screen-space at the image's current corner
/// positions — sized with the renderer's edge-difference math and
/// rotated with the series — so it tracks the painted image on log
/// scales too; gesture detectors convert drag deltas back into
/// math-space via the [PlotRenderContext] inverse projections and
/// forward them to the widget-level `Plot.onImagePositionChanged`
/// callback. The center follows the pointer in screen space
/// regardless of rotation.
///
/// Hosts commit the move by rebuilding the [ImageSeries] with
/// the new `x` / `y`. The overlay does NOT mutate the series
/// itself — it stays out of the data flow and only reports
/// user intent.
///
/// Add to a [Plot] via the editor layer dispatch in plot.dart;
/// only built when at least one ImageSeries has `interactive: true`.
class ImageEditorOverlay extends StatefulWidget {
  /// [ImageSeries] instances whose `interactive` flag is set; one
  /// draggable body is rendered per entry.
  final List<ImageSeries> interactiveImages;

  /// Render context used to convert drag deltas back into math space.
  final PlotRenderContext ctx;

  /// Widget-level drag callback. Receives the dragged series and its
  /// new math-space center; `null` means drags are ignored.
  final void Function(ImageSeries series, Offset newCenter)? onPositionChanged;

  /// Latest sampled frame used to resolve expression-backed centers.
  /// Optional for standalone widget usage with fixed [PlotPoint.at] centers.
  final PlotFrame? frame;

  /// Creates an overlay that renders draggable bodies for each
  /// [interactiveImages] entry using [ctx] for coordinate mapping.
  const ImageEditorOverlay({
    super.key,
    required this.interactiveImages,
    required this.ctx,
    this.frame,
    this.onPositionChanged,
  });

  @override
  State<ImageEditorOverlay> createState() => _ImageEditorOverlayState();
}

class _ImageEditorOverlayState extends State<ImageEditorOverlay> {
  final GlobalKey _stackKey = GlobalKey();

  /// Builds a full-size `Stack` of draggable bodies, or shrinks when empty.
  /// The `ClipRect` hard-edges off-canvas bodies (e.g. a series panned far
  /// outside the viewport) so they neither paint nor hit-test past the overlay
  /// bounds.
  @override
  Widget build(BuildContext context) {
    if (widget.interactiveImages.isEmpty) return const SizedBox.shrink();
    final sampledBySeries = <ImageSeries, SampledImageSeries>{};
    final frame = widget.frame;
    if (frame != null) {
      for (final s in frame.series) {
        if (s is SampledImageSeries && s.source is ImageSeries) {
          sampledBySeries[s.source as ImageSeries] = s;
        }
      }
    }
    return SizedBox.expand(
      child: ClipRect(
        child: Stack(
          key: _stackKey,
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < widget.interactiveImages.length; i++)
              _DraggableImageBody(
                key: ValueKey(widget.interactiveImages[i].id ?? i),
                overlayKey: _stackKey,
                name: PlotLocalizations.of(context)
                    .seriesName(widget.interactiveImages[i], i),
                ctx: widget.ctx,
                series: widget.interactiveImages[i],
                sampled: sampledBySeries[widget.interactiveImages[i]],
                onPositionChanged: widget.onPositionChanged,
              ),
          ],
        ),
      ),
    );
  }
}

class _DraggableImageBody extends StatefulWidget {
  final GlobalKey overlayKey;

  /// What a screen reader calls the image.
  final String name;
  final PlotRenderContext ctx;
  final ImageSeries series;
  final SampledImageSeries? sampled;
  final void Function(ImageSeries series, Offset newCenter)? onPositionChanged;

  const _DraggableImageBody({
    super.key,
    required this.overlayKey,
    required this.name,
    required this.ctx,
    required this.series,
    required this.sampled,
    required this.onPositionChanged,
  });

  @override
  State<_DraggableImageBody> createState() => _DraggableImageBodyState();
}

class _DraggableImageBodyState extends State<_DraggableImageBody> {
  /// Pointer-to-center offset (overlay space) captured at drag start. Driving
  /// the center from the absolute pointer position — rather than summing
  /// per-event deltas onto the last built center — keeps the image glued to
  /// the cursor even when several pan events arrive before the host rebuilds
  /// and the frame is resampled.
  Offset? _grabOffset;

  Offset? _overlayPoint(Offset global) {
    final box =
        widget.overlayKey.currentContext?.findRenderObject() as RenderBox?;
    return box?.globalToLocal(global);
  }

  @override
  Widget build(BuildContext context) {
    final ctx = widget.ctx;
    final series = widget.series;
    final sampled = widget.sampled;
    if (sampled != null && !sampled.isDefined) {
      return const SizedBox.shrink();
    }
    // Prefer literal coordinates so fast drags update the overlay handle on the
    // immediate rebuild without waiting a frame for expression resampling.
    final resolvedCenter = series.center.literalOffset ?? sampled?.center;
    if (resolvedCenter == null ||
        !resolvedCenter.dx.isFinite ||
        !resolvedCenter.dy.isFinite) {
      return const SizedBox.shrink();
    }
    final x = resolvedCenter.dx;
    final y = resolvedCenter.dy;
    // Fail-soft mirror of the renderer's log-axis guard: when any
    // extent corner is unrepresentable, the image itself is skipped, so
    // the drag body must not become a 57 000 px hit target either.
    if (!_imageExtentPlottable(
      x,
      y,
      series.width,
      series.height,
      ctx.config.scale.xScale,
      ctx.config.scale.yScale,
    )) {
      return const SizedBox.shrink();
    }

    final cx = ctx.mapX(x);
    final cy = ctx.mapYForAxis(y, series.yAxis);
    // Edge-difference dims — the same math `ImageSeriesRenderer` uses
    // (`mapX(x ± w/2)`, `mapY(y ± h/2)`), so the body tracks the
    // painted image on log scales too. The old
    // `mapX(x + w) - mapX(x)` form only agrees on linear axes.
    final leftX = ctx.mapX(x - series.width / 2);
    final rightX = ctx.mapX(x + series.width / 2);
    final w = (rightX - leftX).abs();
    final bottomY = ctx.mapYForAxis(y - series.height / 2, series.yAxis);
    final topY = ctx.mapYForAxis(y + series.height / 2, series.yAxis);
    final h = (bottomY - topY).abs();

    if (!w.isFinite || !h.isFinite || w <= 0 || h <= 0) {
      return const SizedBox.shrink();
    }

    final left = cx - w / 2;
    final top = cy - h / 2;

    final body = Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      // Rotated body tracks the painted image's rotation and
      // keeps hit-testing on the visible pixels.
      child: Transform.rotate(
        angle: series.rotation,
        child: MouseRegion(
          cursor: _grabOffset != null
              ? SystemMouseCursors.grabbing
              : SystemMouseCursors.grab,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // The handle offers the moves by name.
            excludeFromSemantics: true,
            onPanDown: (details) {
              final p = _overlayPoint(details.globalPosition);
              _grabOffset = p == null ? null : Offset(cx, cy) - p;
            },
            onPanStart: (details) {
              if (_grabOffset != null) return;
              final p = _overlayPoint(details.globalPosition);
              _grabOffset = p == null ? null : Offset(cx, cy) - p;
            },
            onPanEnd: (_) => _grabOffset = null,
            onPanCancel: () => _grabOffset = null,
            onPanUpdate: (details) {
              // Center-follows-pointer through the exact inverse
              // projections: correct on log axes and with plot padding.
              // The center is the absolute pointer position plus the grab
              // offset, so it tracks the cursor in screen space regardless of
              // rotation and of how many events landed between rebuilds.
              final p = _overlayPoint(details.globalPosition);
              final Offset target;
              final grab = _grabOffset;
              if (p != null && grab != null) {
                target = p + grab;
              } else {
                target = Offset(cx, cy) + details.delta;
              }
              final newX = ctx.unmapX(target.dx);
              final newY = ctx.unmapYForAxis(target.dy, series.yAxis);
              widget.onPositionChanged?.call(series, Offset(newX, newY));
            },
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.blueAccent.withValues(alpha: 0.6),
                  width: 1.5,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final onPositionChanged = widget.onPositionChanged;
    if (onPositionChanged == null || !ctx.config.interaction.enableKeyboard) {
      return body;
    }
    return Positioned.fill(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          body,
          MovableHandle(
            center: Offset(cx, cy),
            size: Size(w, h),
            shape: BoxShape.rectangle,
            label: widget.name,
            value: ctx.formatPoint(x, y, side: series.yAxis),
            focusColor: ctx.config.theme.focusColor,
            onStep: (step, {required isFine}) {
              final to = stepFrom(
                ctx,
                resolvedCenter,
                sideways: step.x,
                up: step.y,
                isFine: isFine,
                side: series.yAxis,
              );
              if (to == null) return null;
              onPositionChanged(series, to);
              return ctx.formatPoint(to.dx, to.dy, side: series.yAxis);
            },
          ),
        ],
      ),
    );
  }
}
