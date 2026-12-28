import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter;
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/label_layout_cache.dart';
import 'package:plotter/src/rendering/painters/plot_painter.dart';
import 'package:plotter/src/sampling/auto_fit/series_bounds.dart';

/// A 400 x 400 canvas that shows [min] to 5 on both axes.
PlotRenderContext shapeContext({
  ScaleSpec scale = const ScaleSpec(),
  double min = -5,
  PlotLocalizations localizations = const PlotLocalizations(),
}) => PlotRenderContext(
  ResolvedConfig(
    viewport: ViewportSpec(xMin: min, xMax: 5, yMin: min, yMax: 5),
    scale: scale,
    localizations: localizations,
  ),
  const PanZoom(),
  const Size(400, 400),
);

/// [series] as the sampler resolves it.
SampledSeries sampleShape(
  PlotSeries series, [
  PlotParameters parameters = PlotParameters.empty,
]) {
  late PlotFrame frame;
  // The sampler's future is complete when it returns.
  SyncExpressionSampler()
      .sample(
        PlotSampleRequest(
          spec: PlotSpec(series: [series]),
          config: shapeContext().config,
          parameters: parameters,
          panZoom: const PanZoom(),
          size: const Size(400, 400),
          revision: 0,
        ),
      )
      .then((result) => frame = result);
  return frame.series.single;
}

/// What a pointer at the data point [world] finds on [series].
SnapResult snapShape(
  PlotSeries series,
  Offset world, {
  PlotRenderContext? on,
  PlotParameters parameters = PlotParameters.empty,
}) {
  final ctx = on ?? shapeContext();
  return PlotPainterUtils.rendererFor(series)!
      .snapTo(ctx.worldToCanvas(world), ctx, sampleShape(series, parameters))!;
}

/// The box that automatic zoom gives to [series], with y going up.
Rect shapeBounds(PlotSeries series) {
  final points = boundsOf(sampleShape(series));
  final x = [for (final p in points) p.dx]..sort();
  final y = [for (final p in points) p.dy]..sort();
  return Rect.fromLTRB(x.first, y.first, x.last, y.last);
}

/// The texts that [series] writes on the canvas, with their layout.
Map<String, TextPainter> textsOf(
  PlotSeries series, [
  PlotLocalizations localizations = const PlotLocalizations(),
]) {
  LabelLayoutCache.instance.clear();
  final recorder = PictureRecorder();
  PlotPainterUtils.rendererFor(series)!.render(
    Canvas(recorder),
    shapeContext(localizations: localizations),
    sampleShape(series),
    const Color(0xFF0000FF),
  );
  recorder.endRecording().dispose();
  return LabelLayoutCache.instance.layouts;
}

/// How many pixels of the square around the data point [world] are painted,
/// when [series] is drawn alone. The square reaches [reach] pixels each way.
Future<int> inkAt(PlotSeries series, Offset world, {int reach = 2}) async =>
    (await _pixelsAt(series, world, reach)).where((c) => c.a > 0).length;

/// The color of the pixel at the data point [world], when [series] is drawn
/// alone in blue.
Future<Color> colorAt(PlotSeries series, Offset world) async =>
    (await _pixelsAt(series, world, 0)).single;

Future<List<Color>> _pixelsAt(
  PlotSeries series,
  Offset world,
  int reach,
) async {
  final ctx = shapeContext();
  final recorder = PictureRecorder();
  PlotPainterUtils.rendererFor(series)!.render(
    Canvas(recorder),
    ctx,
    sampleShape(series),
    const Color(0xFF0000FF),
  );
  final image = await recorder.endRecording().toImage(400, 400);
  final bytes = (await image.toByteData())!;
  image.dispose();
  final at = ctx.worldToCanvas(world);
  return [
    for (var dx = -reach; dx <= reach; dx++)
      for (var dy = -reach; dy <= reach; dy++)
        _pixel(bytes, at.dx.round() + dx, at.dy.round() + dy),
  ];
}

Color _pixel(ByteData bytes, int x, int y) {
  final at = (y * 400 + x) * 4;
  return Color.fromARGB(
    bytes.getUint8(at + 3),
    bytes.getUint8(at),
    bytes.getUint8(at + 1),
    bytes.getUint8(at + 2),
  );
}
