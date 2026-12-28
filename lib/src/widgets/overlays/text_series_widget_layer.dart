import 'package:material_ui/material_ui.dart';

import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import '../../rendering/plot_render_context.dart';
import '../rotation.dart';

/// Builds the widget overlay for a [TextSeries] that opted into the
/// widget path with `widgetOverlay: true`.
///
/// The builder receives the raw series so it can call `resolvedText()`
/// to honor substitutions and read styling fields itself; this layer
/// only positions the returned widget at the sampled `(x, y)`. Declared
/// here (in the widget layer) instead of in `src/series/` so the data
/// model stays free of Flutter `Widget` / `BuildContext` types.
typedef TextSeriesBuilder = Widget Function(
  BuildContext context,
  TextSeries series,
);

/// Widget layer that paints every [TextSeries] whose `widgetOverlay`
/// is `true`, in world coordinates, using the host-supplied [builder].
///
/// Each series is wrapped in an `Align` (driven by the series'
/// `textAlign`) and laid out at its intrinsic size. The layer sits in
/// the plot's overlay stack between the data and the crosshair /
/// legend, so the labels stay on top of curves and grid lines but
/// underneath the crosshair — same z-order as [LatexAnnotationLayer].
///
/// The plot passes the live [PlotFrame] and [PlotRenderContext] to
/// the layer on every viewport/parameter change so the position
/// follows the latest sampled `(x, y)` (and so dragging a
/// `DraggablePoint` re-evaluates the expressions).
class TextSeriesWidgetLayer extends StatelessWidget {
  /// `TextSeries` instances that opted into the widget path with
  /// `widgetOverlay: true`. The plot filters `spec.series` before
  /// passing the list in; this layer re-checks the flag defensively.
  final List<TextSeries> widgetSeries;

  /// Host-supplied renderer invoked once per opted-in series. Replaces
  /// the old per-series builder so the data layer stays pure.
  final TextSeriesBuilder builder;

  /// Latest sampled frame. Each series' `(x, y)` is looked up
  /// here; series without a matching `SampledTextSeries` (the
  /// sampler hasn't produced one yet) are silently skipped.
  final PlotFrame? frame;

  /// Render context whose `mapX` / `mapYForAxis` convert world
  /// coordinates to screen pixels for the current viewport.
  final PlotRenderContext ctx;

  /// Creates a layer that paints the [widgetOverlay]-enabled entries
  /// in [widgetSeries] at their sampled positions in [frame], using
  /// [ctx] for math→screen mapping and [builder] to build each label.
  const TextSeriesWidgetLayer({
    super.key,
    required this.widgetSeries,
    required this.frame,
    required this.ctx,
    required this.builder,
  });

  /// Builds a `Stack` of rotated, aligned widgets at each series'
  /// sampled `(x, y)`.
  @override
  Widget build(BuildContext context) {
    if (widgetSeries.isEmpty || frame == null) {
      return const SizedBox.shrink();
    }
    // Map each series to its sampled (x, y). O(n) over a tiny list
    // (TextSeries is per-label, not per-point) so the dict-build
    // is fine.
    final sampled = <TextSeries, SampledTextSeries>{};
    for (final s in frame!.series) {
      if (s is SampledTextSeries && s.source is TextSeries) {
        sampled[s.source as TextSeries] = s;
      }
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final series in widgetSeries)
          if (series.widgetOverlay)
            if (sampled[series] case final s?) _buildSeries(context, series, s),
      ],
    );
  }

  Widget _buildSeries(
    BuildContext context,
    TextSeries series,
    SampledTextSeries s,
  ) {
    if (!series.widgetOverlay) return const SizedBox.shrink();
    final x = s.x;
    final y = s.y;
    if (!x.isFinite || !y.isFinite) return const SizedBox.shrink();
    final offset = series.offset;
    final rotation = series.rotation;
    if (!offset.dx.isFinite ||
        !offset.dy.isFinite ||
        !rotation.isFinite ||
        !series.fontSize.isFinite ||
        series.fontSize <= 0) {
      return const SizedBox.shrink();
    }

    final cx = ctx.mapX(x) + offset.dx;
    final cy = ctx.mapYForAxis(y, series.yAxis) + offset.dy;

    // Layout strategy:
    // 1. RotatedAt positions the child at (cx, cy) and rotates it
    //    around that pivot (same contract as TextAnnotation and
    //    LatexAnnotation). 2. FractionalTranslation shifts the child
    //    so its textAlign anchor lands on the pivot — the same anchor
    //    the canvas path uses (center/right/left edge, always
    //    vertically centered). A bare Align is a no-op here: inside
    //    the intrinsic-size Positioned it sizes to the child, so
    //    alignment never shifts anything. 3. IgnorePointer so taps
    //    pass through to the canvas below.
    return RotatedAt(
      pivot: Offset(cx, cy),
      rotation: rotation,
      child: IgnorePointer(
        child: FractionalTranslation(
          translation: _anchorFraction(series.textAlign),
          child: builder(context, series),
        ),
      ),
    );
  }
}

/// Canvas-matching anchor as a fraction of child size: horizontal
/// textAlign edge (or center), always vertically centered — mirrors
/// the dx/dy math in TextSeriesRenderer.
Offset _anchorFraction(TextAlign t) => switch (t) {
  TextAlign.center => const Offset(-0.5, -0.5),
  TextAlign.left ||
  TextAlign.start ||
  TextAlign.justify => const Offset(0, -0.5),
  TextAlign.right || TextAlign.end => const Offset(-1.0, -0.5),
};
