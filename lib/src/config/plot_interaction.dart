import 'package:equatable/equatable.dart';

import '../core/enums.dart';

/// Groups all interaction and control visibility flags for a plot.
///
/// The default constructor (`const PlotInteraction()`) enables every
/// interactive feature with `enableSnapToGrid: false` and bounded pan/zoom.
/// Use [PlotInteraction.none] for display-only plots or
/// [PlotInteraction.unbounded] for infinite-canvas exploration.
final class PlotInteraction extends Equatable {
  /// Allow single-finger drag to pan the viewport.
  final bool enablePan;

  /// Allow pinch-to-zoom and double-tap zoom.
  final bool enableZoom;

  /// Allow drag-selecting a rectangle to zoom into that region.
  final bool enableZoomToRect;

  /// Allow arrow keys (pan), `+`/`-` (zoom), and `R` (reset).
  final bool enableKeyboard;

  /// Show crosshair lines at the cursor position.
  final bool enableCrosshair;

  /// Snap the cursor to the nearest plotted curve when hovering.
  final bool enableSnapToCurve;

  /// Snap the cursor and dragged points to the grid intersections.
  final bool enableSnapToGrid;

  /// Allow mouse wheel / trackpad scroll to zoom.
  final bool enableScrollZoom;

  /// Show floating +/-/reset zoom buttons.
  final bool showZoomControls;

  /// Show a fit-to-data button in the floating control dock.
  final bool showFitButton;

  /// Show a fullscreen toggle button in the floating control dock.
  final bool showFullscreenButton;

  /// Show a help button opening the keyboard-shortcut dialog.
  final bool showHelpButton;

  /// Minimum zoom multiplier relative to initial bounds.
  final double minZoom;

  /// Maximum zoom multiplier relative to initial bounds.
  final double maxZoom;

  /// Skip resampling expression series while a pan gesture is active.
  final bool deferSeriesUpdateDuringPan;

  /// Request keyboard focus automatically when the widget mounts.
  final bool autofocus;

  /// Draw a short tangent segment through the snap point when hovering on a
  /// smooth curve.
  final bool showTangentOnSnap;

  /// Skip the pan clamp in [PanZoom.clamp] for infinite-canvas panning.
  final bool unboundedPan;

  /// Skip the zoom clamp in [PanZoom.clamp].
  final bool unboundedZoom;

  /// Whether more than one series can be selected at a time.
  ///
  /// A click still selects one series alone, and a click with Shift, Ctrl or Cmd
  /// held down adds one or takes it out again. So does every tap with a finger,
  /// and every row of the legend. Off by default.
  final bool enableMultiSelect;

  /// When curve points of interest (roots, extrema, intersections) are shown.
  final PoiVisibility poiVisibility;

  /// Creates an interaction configuration. Requires `minZoom > 0` and
  /// `minZoom <= maxZoom`.
  const PlotInteraction({
    this.enablePan = true,
    this.enableZoom = true,
    this.enableZoomToRect = true,
    this.enableKeyboard = true,
    this.enableCrosshair = true,
    this.enableSnapToCurve = true,
    this.enableSnapToGrid = false,
    this.enableScrollZoom = true,
    this.showZoomControls = true,
    this.showFitButton = true,
    this.showFullscreenButton = true,
    this.showHelpButton = true,
    this.minZoom = 0.1,
    this.maxZoom = 50.0,
    this.deferSeriesUpdateDuringPan = false,
    this.autofocus = false,
    this.showTangentOnSnap = false,
    this.unboundedPan = false,
    this.unboundedZoom = false,
    this.enableMultiSelect = false,
    this.poiVisibility = PoiVisibility.onSelected,
  }) : assert(minZoom > 0, 'minZoom must be positive'),
       assert(minZoom <= maxZoom, 'minZoom must be <= maxZoom');

  /// Disables every interaction flag and suppresses all points of interest.
  static const none = PlotInteraction(
    enablePan: false,
    enableZoom: false,
    enableZoomToRect: false,
    enableKeyboard: false,
    enableCrosshair: false,
    enableSnapToCurve: false,
    enableScrollZoom: false,
    showZoomControls: false,
    showFitButton: false,
    showFullscreenButton: false,
    showHelpButton: false,
    deferSeriesUpdateDuringPan: false,
    showTangentOnSnap: false,
    unboundedPan: false,
    unboundedZoom: false,
    poiVisibility: PoiVisibility.none,
  );

  /// Standard interactions with both [unboundedPan] and [unboundedZoom] enabled.
  static const unbounded = PlotInteraction(
    unboundedPan: true,
    unboundedZoom: true,
  );

  /// Returns a copy with the given fields replaced.
  PlotInteraction copyWith({
    bool? enablePan,
    bool? enableZoom,
    bool? enableZoomToRect,
    bool? enableKeyboard,
    bool? enableCrosshair,
    bool? enableSnapToCurve,
    bool? enableSnapToGrid,
    bool? enableScrollZoom,
    bool? showZoomControls,
    bool? showFitButton,
    bool? showFullscreenButton,
    bool? showHelpButton,
    double? minZoom,
    double? maxZoom,
    bool? deferSeriesUpdateDuringPan,
    bool? autofocus,
    bool? showTangentOnSnap,
    bool? unboundedPan,
    bool? unboundedZoom,
    bool? enableMultiSelect,
    PoiVisibility? poiVisibility,
  }) => PlotInteraction(
    enablePan: enablePan ?? this.enablePan,
    enableZoom: enableZoom ?? this.enableZoom,
    enableZoomToRect: enableZoomToRect ?? this.enableZoomToRect,
    enableKeyboard: enableKeyboard ?? this.enableKeyboard,
    enableCrosshair: enableCrosshair ?? this.enableCrosshair,
    enableSnapToCurve: enableSnapToCurve ?? this.enableSnapToCurve,
    enableSnapToGrid: enableSnapToGrid ?? this.enableSnapToGrid,
    enableScrollZoom: enableScrollZoom ?? this.enableScrollZoom,
    showZoomControls: showZoomControls ?? this.showZoomControls,
    showFitButton: showFitButton ?? this.showFitButton,
    showFullscreenButton: showFullscreenButton ?? this.showFullscreenButton,
    showHelpButton: showHelpButton ?? this.showHelpButton,
    minZoom: minZoom ?? this.minZoom,
    maxZoom: maxZoom ?? this.maxZoom,
    deferSeriesUpdateDuringPan:
        deferSeriesUpdateDuringPan ?? this.deferSeriesUpdateDuringPan,
    autofocus: autofocus ?? this.autofocus,
    showTangentOnSnap: showTangentOnSnap ?? this.showTangentOnSnap,
    unboundedPan: unboundedPan ?? this.unboundedPan,
    unboundedZoom: unboundedZoom ?? this.unboundedZoom,
    enableMultiSelect: enableMultiSelect ?? this.enableMultiSelect,
    poiVisibility: poiVisibility ?? this.poiVisibility,
  );

  @override
  List<Object?> get props => [
    enablePan,
    enableZoom,
    enableZoomToRect,
    enableKeyboard,
    enableCrosshair,
    enableSnapToCurve,
    enableSnapToGrid,
    enableScrollZoom,
    showZoomControls,
    showFitButton,
    showFullscreenButton,
    showHelpButton,
    minZoom,
    maxZoom,
    deferSeriesUpdateDuringPan,
    autofocus,
    showTangentOnSnap,
    unboundedPan,
    unboundedZoom,
    enableMultiSelect,
    poiVisibility,
  ];
}
