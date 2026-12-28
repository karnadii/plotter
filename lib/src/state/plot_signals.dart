import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../rendering/interfaces/series_renderer.dart';
import '../frame/plot_frame.dart';
import '../series/plot_parameters.dart';
import '../frame/poi_hit.dart';
import '../series/plot_series.dart';
import 'interaction_handler.dart';
import '../rendering/pan_zoom.dart';

/// Bundle of user-facing reactive notifiers for a [Plot].
///
/// All entries are owned by the controller (or delegated from
/// [InteractionHandler] via the controller) so a single
/// `controller.signals.X` reference stays stable for the lifetime
/// of the controller. Read via [PlotController.signals].
///
/// **Gesture-internal mechanics** (raw mouse position, panning/dragging
/// flags, pinch focal point, zoom-to-rect selection corners) are
/// intentionally NOT exposed here. They are painter state, not consumer
/// API, and stay on `InteractionHandler` for the painter to consume
/// directly. What IS exposed are the consumer-facing outcomes built on
/// top of them: snap hits, POI hover/selection, the selection pill
/// position, and the cursor shape overlays need to render.
final class PlotSignals {
  /// Made by the [PlotController]; read it from [PlotController.signals].
  @internal
  PlotSignals({
    required this.panZoom,
    required this.parameters,
    required this.selectedSeries,
    required this.cursorSnap,
    required this.activePoi,
    required this.hoveredPoi,
    required this.pinnedPois,
    required this.selectedSeriesPosition,
    required this.cursor,
    required this.pointer,
    required this.frame,
    required this.diagnostic,
  });

  /// Pan/zoom state. Fires on every viewport mutation: pinch/zoom
  /// gestures, programmatic `mutatePanZoom` calls, and
  /// `animateTo` ticks.
  final ValueListenable<PanZoom> panZoom;

  /// Draggable-point parameter bundle. Fires when a user drags a
  /// [DraggablePoint] on the canvas. Stays at the initial value
  /// until the first drag.
  final ValueListenable<PlotParameters> parameters;

  /// The selected series, as they were when they were selected. Fires when one
  /// is added or taken out, and not when a selected one is edited:
  /// [PlotController.selectedSeries] has them as they are now.
  final ValueListenable<List<PlotSeries>> selectedSeries;

  /// Cursor-snap result, or `null` if the cursor is not over a
  /// curve within the snap radius. Fires on every cursor move
  /// that changes the snap state.
  final ValueListenable<SnapResult?> cursorSnap;

  /// Currently selected point-of-interest paired with its series,
  /// or `null` when no POI is selected. Fires on tap-near-marker
  /// and `clearPoiSelection`.
  final ValueListenable<PoiHit?> activePoi;

  /// Currently hovered point-of-interest paired with its series,
  /// or `null` when no POI is hovered. Fires on every cursor move
  /// within the POI marker radius.
  final ValueListenable<PoiHit?> hoveredPoi;

  /// List of persistent clicked POIs (multi-select state). Fires
  /// when a POI is added or removed.
  final ValueListenable<List<PoiHit>> pinnedPois;

  /// Canvas-space position of the selected-series pill, used by
  /// overlay positioning. Fires when the selected series changes
  /// or the viewport pans while a series is selected.
  final ValueListenable<Offset?> selectedSeriesPosition;

  /// Mouse cursor shape. Fires when the cursor should change
  /// (over a draggable point, panning, etc.).
  final ValueListenable<MouseCursor> cursor;

  /// Canvas-space pointer position, or `null` when the pointer is outside the
  /// plot. Fires on every pointer move. This is what `ProbeOverlay.cursor`
  /// takes; [cursor] is only the cursor *shape*.
  final ValueListenable<Offset?> pointer;

  /// The latest sampled frame, or `null` before the first one. A new frame
  /// arrives on every sampling pass (pans and zooms included), compared by
  /// identity, so use [diagnostic] or [panZoom] when you only care about a
  /// change in one aspect.
  final ValueListenable<PlotFrame?> frame;

  /// Why the latest frame is incomplete, or `null` when it is fine: an invalid
  /// expression, a missing renderer, a degenerate range, or a sampler that
  /// threw ([PlotFrameFailureCause.samplerThrew]). Notifies only when the
  /// diagnostic changes.
  final ValueListenable<PlotFrameDiagnostic?> diagnostic;
}
