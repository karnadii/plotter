import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../frame/plot_frame.dart';
import '../../frame/poi_hit.dart';
import '../../rendering/pan_zoom.dart';
import '../../rendering/plot_render_context.dart';
import '../../rendering/resolved_config.dart';

/// A widget of your own on top of the plot.
///
/// Pass a list of them to `Plot.overlays`. The plot builds them again on every
/// change of the view, and [PlotOverlayContext] says where things are on the
/// canvas.
///
/// ```dart
/// class CenterBadge extends PlotOverlay {
///   const CenterBadge();
///
///   @override
///   Widget build(BuildContext context, PlotOverlayContext plot) {
///     final (x, y) = (plot.view.mapX(2), plot.view.mapY(3));
///     return Positioned(left: x, top: y, child: const Text('Here'));
///   }
/// }
/// ```
///
/// Overlays are the children of a `Stack` that fills the plot, so `Positioned`
/// and `Align` both work. Wrap one that should let gestures through in an
/// `IgnorePointer`. `ProbeOverlay` and `PoiDetailCardOverlay` are ready to use.
abstract class PlotOverlay {
  /// Lets subclasses be `const`.
  const PlotOverlay();

  /// Builds the widget for the plot as it is shown now.
  Widget build(BuildContext context, PlotOverlayContext plot);
}

/// What a [PlotOverlay] knows about the plot under it.
final class PlotOverlayContext {
  /// Creates the context. The plot does this for you; make one yourself only to
  /// test an overlay.
  const PlotOverlayContext({
    required this.view,
    required this.pointer,
    required this.activePoi,
    required this.clearPoiSelection,
    this.frame,
  });

  /// What is shown, and where: `view.mapX` and `view.mapY` give the place of a
  /// value on the canvas, `view.unmapX` and `view.unmapY` the way back.
  final PlotRenderContext view;

  /// The sampled series, or null before the first ones are there.
  final PlotFrame? frame;

  /// Where the pointer is on the canvas, or null when it isn't over the plot.
  final ValueListenable<Offset?> pointer;

  /// The point of interest that the reader selected, or null.
  final ValueListenable<PoiHit?> activePoi;

  /// Lets go of the selected point of interest.
  final VoidCallback clearPoiSelection;

  /// The settings of the plot, with its theme.
  ResolvedConfig get config => view.config;

  /// How far the reader moved and zoomed.
  PanZoom get panZoom => view.panZoom;
}
