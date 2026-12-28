part of 'plot_controller.dart';

/// The series of [frame] that are drawn entirely inside the box [canvas].
List<PlotSeries> _seriesInside(
  Rect canvas,
  PlotFrame? frame,
  PlotRenderContext view,
) => [
  for (final sampled in frame?.series ?? const <SampledSeries>[])
    if (sampled.source.visible && _isInside(sampled, canvas, view))
      sampled.source,
];

bool _isInside(SampledSeries sampled, Rect canvas, PlotRenderContext view) {
  if (fillsView(sampled.source)) return false;
  final points = boundsOf(sampled);
  return points.isNotEmpty &&
      points.every((p) {
        final at = view.worldToCanvas(p, sampled.source.yAxis);
        return p.isFinite &&
            at.dx >= canvas.left &&
            at.dx <= canvas.right &&
            at.dy >= canvas.top &&
            at.dy <= canvas.bottom;
      });
}
