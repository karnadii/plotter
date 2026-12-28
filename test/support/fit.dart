import 'dart:ui';

import 'package:plotter/plotter.dart';
import 'package:plotter/src/sampling/auto_fit/auto_fit.dart';

/// Fits both axes to [series]. [window] is the view that is taken where nothing
/// says which one to show.
ViewportSpec? fitSeries(
  List<PlotSeries> series, {
  ViewportSpec window = const ViewportSpec(),
  bool? lockAspectRatio,
  PlotParameters parameters = PlotParameters.empty,
  ScaleSpec scale = const ScaleSpec(),
  PlotRenderers renderers = const PlotRenderers.empty(),
}) => SyncExpressionSampler().fit(
  PlotSampleRequest(
    spec: PlotSpec(series: series),
    config: ResolvedConfig(
      viewport: window,
      scale: scale,
      renderers: renderers,
    ),
    panZoom: const PanZoom(),
    size: const Size(400, 300),
    parameters: parameters,
    revision: 1,
  ),
  viewport: ViewportSpec(lockAspectRatio: lockAspectRatio),
);

/// Fits both axes to an already sampled [frame].
ViewportSpec? fitSampled(
  PlotFrame frame, {
  ViewportSpec window = const ViewportSpec(),
  bool? lockAspectRatio,
}) => fitFrame(
  frame,
  viewport: ViewportSpec(lockAspectRatio: lockAspectRatio),
  window: window,
);
