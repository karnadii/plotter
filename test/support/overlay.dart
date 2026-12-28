import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:plotter/plotter.dart';

/// Builds [overlay] over a plot of [size] that isn't there.
Widget buildOverlay(
  PlotOverlay overlay, {
  required ResolvedConfig config,
  PanZoom panZoom = const PanZoom(),
  Size size = const Size(800, 600),
  ValueListenable<Offset?>? pointer,
  ValueListenable<PoiHit?>? activePoi,
  VoidCallback? clearPoiSelection,
}) => Builder(
  builder: (context) => overlay.build(
    context,
    PlotOverlayContext(
      view: PlotRenderContext(config, panZoom, size),
      pointer: pointer ?? const _Never(),
      activePoi: activePoi ?? const _Never(),
      clearPoiSelection: clearPoiSelection ?? () {},
    ),
  ),
);

class _Never extends ValueListenable<Never?> {
  const _Never();

  @override
  Null get value => null;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
